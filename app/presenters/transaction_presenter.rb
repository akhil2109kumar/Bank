class TransactionPresenter
  def initialize(transaction)
    @transaction = transaction
  end

  def as_json(*)
    h = {
      id: transaction.id,
      kind: transaction.kind,
      status: transaction.status,
      amount: transaction.amount / 100.0,
      amount_cents: transaction.amount,
      currency: transaction.currency,
      balance_after: transaction.balance_after / 100.0,
      reference_id: transaction.reference_id,
      created_at: transaction.created_at
    }
    if transaction.failed?
      reason = transaction.metadata["failure_reason"] || transaction.metadata[:failure_reason]
      h[:failure_reason] = reason if reason.present?
    end
    h
  end

  private

  attr_reader :transaction
end
