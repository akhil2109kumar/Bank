module AccountOperations
  class Withdraw
    def self.call(**kwargs) = new(**kwargs).call

    def initialize(account:, amount_cents:, currency:, idempotency_key:)
      @account = account
      @amount_cents = amount_cents
      @currency = currency
      @idempotency_key = idempotency_key
    end

    def call
      return Result.fail(:INVALID_AMOUNT, "Amount must be a positive integer") unless valid_amount?
      return Result.fail(:CURRENCY_MISMATCH, "Currency does not match account") unless currency_matches?

      ActiveRecord::Base.transaction do
        acct = Account.lock.find(@account.id)

        if acct.closed?
          record_failed_withdraw(acct, "account_closed")
          return Result.fail(:ACCOUNT_CLOSED, "Account is closed")
        end

        if acct.balance < @amount_cents
          record_failed_withdraw(acct, "insufficient_funds")
          return Result.fail(:INSUFFICIENT_FUNDS, "Insufficient funds")
        end

        new_balance = acct.balance - @amount_cents
        acct.update!(balance: new_balance)

        txn = acct.transactions.create!(
          kind: :withdraw,
          status: :completed,
          amount: @amount_cents,
          currency: @currency,
          reference_id: @idempotency_key,
          balance_after: new_balance
        )

        Rails.logger.info(
          event: "withdraw",
          account_id: acct.id,
          amount_cents: @amount_cents,
          balance_after: new_balance,
          reference_id: @idempotency_key
        )

        Result.ok(txn)
      end
    rescue ActiveRecord::RecordNotUnique
      replay_withdraw_idempotency
    rescue ActiveRecord::RecordInvalid => e
      Result.fail(:VALIDATION_ERROR, e.message)
    end

    private

    def record_failed_withdraw(acct, failure_reason)
      acct.transactions.create!(
        kind: :withdraw,
        status: :failed,
        amount: @amount_cents,
        currency: @currency,
        reference_id: @idempotency_key,
        balance_after: acct.balance,
        metadata: { "failure_reason" => failure_reason }
      )
    end

    def replay_withdraw_idempotency
      txn = Transaction.find_by(
        account_id: @account.id,
        reference_id: @idempotency_key,
        kind: :withdraw
      )
      return Result.fail(:DUPLICATE_REQUEST, "Duplicate idempotency key") unless txn

      case txn.status
      when "completed"
        Result.ok(txn)
      when "failed"
        code, message = FailureResponses.for_reason(txn.metadata["failure_reason"])
        Result.fail(code, message)
      else
        Result.fail(:DUPLICATE_REQUEST, "Duplicate idempotency key")
      end
    end

    def valid_amount? = @amount_cents.is_a?(Integer) && @amount_cents > 0
    def currency_matches? = @currency == @account.currency
  end
end
