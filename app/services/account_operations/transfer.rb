module AccountOperations
  class Transfer
    def self.call(**kwargs) = new(**kwargs).call

    def initialize(from_account:, to_account_number:, amount_cents:, currency:, idempotency_key:)
      @from_account      = from_account
      @to_account_number = to_account_number
      @amount_cents      = amount_cents
      @currency          = currency
      @idempotency_key   = idempotency_key
    end

    def call
      return Result.fail(:INVALID_AMOUNT, "Amount must be a positive integer") unless valid_amount?
      return Result.fail(:CURRENCY_MISMATCH, "Currency does not match account") unless currency_matches?

      to_acct_lookup = Account.find_by(account_number: @to_account_number)
      return Result.fail(:NOT_FOUND, "Destination account not found") unless to_acct_lookup

      if @from_account.id == to_acct_lookup.id
        return Result.fail(:INVALID_AMOUNT, "Cannot transfer to the same account")
      end

      ActiveRecord::Base.transaction do
        ids = [ @from_account.id, to_acct_lookup.id ].sort
        locked = Account.lock.where(id: ids).order(:id).to_a
        src = locked.find { |a| a.id == @from_account.id }
        dst = locked.find { |a| a.id == to_acct_lookup.id }

        return Result.fail(:ACCOUNT_CLOSED, "Source account is closed")      if src.closed?
        return Result.fail(:ACCOUNT_CLOSED, "Destination account is closed") if dst.closed?
        return Result.fail(:INSUFFICIENT_FUNDS, "Insufficient funds") if src.balance < @amount_cents

        if dst.currency != @currency
          return Result.fail(:CURRENCY_MISMATCH, "Destination account currency mismatch")
        end

        src_new_balance = src.balance - @amount_cents
        dst_new_balance = dst.balance + @amount_cents

        src.update!(balance: src_new_balance)
        dst.update!(balance: dst_new_balance)

        transfer_record = ::Transfer.create!(from_account_id: src.id, to_account_id: dst.id, amount_cents: @amount_cents,
                                           currency: @currency, reference_id: @idempotency_key, status: :completed)

        src.transactions.create!(kind: :transfer_out, amount: @amount_cents, currency: @currency, reference_id: @idempotency_key,
                                 related_account_id: dst.id, balance_after: src_new_balance)

        dst.transactions.create!(kind: :transfer_in, amount: @amount_cents, currency: @currency, reference_id: @idempotency_key,
                                 related_account_id: src.id, balance_after: dst_new_balance)

        Rails.logger.info(
          event: "transfer",
          from_account: src.id,
          to_account: dst.id,
          amount_cents: @amount_cents,
          reference_id: @idempotency_key
        )

        Result.ok(transfer_record)
      end
    rescue ActiveRecord::RecordNotUnique
      Result.fail(:DUPLICATE_REQUEST, "Duplicate idempotency key")
    rescue ActiveRecord::RecordInvalid => e
      Result.fail(:VALIDATION_ERROR, e.message)
    end

    private

    def valid_amount? = @amount_cents.is_a?(Integer) && @amount_cents > 0
    def currency_matches? = @currency == @from_account.currency
  end
end
