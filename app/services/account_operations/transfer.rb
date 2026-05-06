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
      fail_early = validate_preflight
      return fail_early if fail_early

      destination = Account.find_by(account_number: @to_account_number)
      return Result.fail(:NOT_FOUND, "Destination account not found") unless destination

      return Result.fail(:INVALID_AMOUNT, "Cannot transfer to the same account") if same_account?(destination)

      ActiveRecord::Base.transaction { execute_transfer(destination) }
    rescue ActiveRecord::RecordNotUnique
      replay_transfer_idempotency
    rescue ActiveRecord::RecordInvalid => e
      Result.fail(:VALIDATION_ERROR, e.message)
    end

    private

    def validate_preflight
      return Result.fail(:INVALID_AMOUNT, "Amount must be a positive integer") unless valid_amount?
      return Result.fail(:CURRENCY_MISMATCH, "Currency does not match account") unless currency_matches?

      nil
    end

    def same_account?(destination)
      @from_account.id == destination.id
    end

    def execute_transfer(destination)
      src, dst = lock_accounts_pair(destination)
      guarded = guard_transfer_rules(src, dst)
      return guarded if guarded.failure?

      src_new_balance, dst_new_balance = apply_balance_updates!(src, dst)

      transfer_record = create_completed_transfer_record!(src, dst)
      create_completed_ledger_lines!(src, dst, src_new_balance, dst_new_balance)
      log_transfer_completed(src, dst)

      Result.ok(transfer_record)
    end

    def lock_accounts_pair(destination)
      ids = [ @from_account.id, destination.id ].sort
      locked = Account.lock.where(id: ids).order(:id).to_a
      src = locked.find { |a| a.id == @from_account.id }
      dst = locked.find { |a| a.id == destination.id }
      [ src, dst ]
    end

    def guard_transfer_rules(src, dst)
      return fail_transfer_recorded(src, dst, "source_account_closed", :ACCOUNT_CLOSED, "Source account is closed") if src.closed?
      return fail_transfer_recorded(src, dst, "destination_account_closed", :ACCOUNT_CLOSED, "Destination account is closed") if dst.closed?
      return fail_transfer_recorded(src, dst, "destination_currency_mismatch", :CURRENCY_MISMATCH, "Destination account currency mismatch") if dst.currency != @currency
      return fail_transfer_recorded(src, dst, "insufficient_funds", :INSUFFICIENT_FUNDS, "Insufficient funds") if src.balance < @amount_cents

      Result.ok(nil)
    end

    def apply_balance_updates!(src, dst)
      src_new_balance = src.balance - @amount_cents
      dst_new_balance = dst.balance + @amount_cents
      src.update!(balance: src_new_balance)
      dst.update!(balance: dst_new_balance)
      [ src_new_balance, dst_new_balance ]
    end

    def create_completed_transfer_record!(src, dst)
      ::Transfer.create!(
        from_account_id: src.id,
        to_account_id: dst.id,
        amount_cents: @amount_cents,
        currency: @currency,
        reference_id: @idempotency_key,
        status: :completed
      )
    end

    def create_completed_ledger_lines!(src, dst, src_new_balance, dst_new_balance)
      src.transactions.create!(
        kind: :transfer_out,
        status: :completed,
        amount: @amount_cents,
        currency: @currency,
        reference_id: @idempotency_key,
        related_account_id: dst.id,
        balance_after: src_new_balance
      )

      dst.transactions.create!(
        kind: :transfer_in,
        status: :completed,
        amount: @amount_cents,
        currency: @currency,
        reference_id: @idempotency_key,
        related_account_id: src.id,
        balance_after: dst_new_balance
      )
    end

    def log_transfer_completed(src, dst)
      Rails.logger.info(
        event: "transfer",
        from_account: src.id,
        to_account: dst.id,
        amount_cents: @amount_cents,
        reference_id: @idempotency_key
      )
    end

    def fail_transfer_recorded(src, dst, failure_reason, error_code, message)
      record_failed_transfer(src, dst, failure_reason)
      Result.fail(error_code, message)
    end

    def record_failed_transfer(src, dst, failure_reason)
      ::Transfer.create!(
        from_account_id: src.id,
        to_account_id: dst.id,
        amount_cents: @amount_cents,
        currency: @currency,
        reference_id: @idempotency_key,
        status: :failed
      )

      src.transactions.create!(
        kind: :transfer_out,
        status: :failed,
        amount: @amount_cents,
        currency: @currency,
        reference_id: @idempotency_key,
        related_account_id: dst.id,
        balance_after: src.balance,
        metadata: { "failure_reason" => failure_reason }
      )
    end

    def replay_transfer_idempotency
      existing = ::Transfer.find_by(reference_id: @idempotency_key)
      return Result.fail(:DUPLICATE_REQUEST, "Duplicate idempotency key") unless existing

      case existing.status
      when "completed"
        Result.ok(existing)
      when "failed"
        txn = Transaction.find_by(
          account_id: @from_account.id,
          reference_id: @idempotency_key,
          kind: :transfer_out
        )
        code, message = FailureResponses.for_reason(txn&.metadata&.dig("failure_reason"))
        Result.fail(code, message)
      else
        Result.fail(:DUPLICATE_REQUEST, "Duplicate idempotency key")
      end
    end

    def valid_amount? = @amount_cents.is_a?(Integer) && @amount_cents > 0
    def currency_matches? = @currency == @from_account.currency
  end
end
