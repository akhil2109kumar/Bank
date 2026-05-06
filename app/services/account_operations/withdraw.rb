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

        return Result.fail(:ACCOUNT_CLOSED, "Account is closed") if acct.closed?
        return Result.fail(:INSUFFICIENT_FUNDS,  "Insufficient funds") if acct.balance < @amount_cents

        new_balance = acct.balance - @amount_cents
        acct.update!(balance: new_balance)

        txn = acct.transactions.create!(
          kind: :withdraw,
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
      Result.fail(:DUPLICATE_REQUEST, "Duplicate idempotency key")
    rescue ActiveRecord::RecordInvalid => e
      Result.fail(:VALIDATION_ERROR, e.message)
    end

    private

    def valid_amount? = @amount_cents.is_a?(Integer) && @amount_cents > 0
    def currency_matches? = @currency == @account.currency
  end
end
