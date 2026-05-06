class TransactionPresenter
  def initialize(transaction)
    @transaction = transaction
  end

  def as_json(*)
    {
      id: transaction.id,
      kind: transaction.kind,
      amount: transaction.amount / 100.0,
      amount_cents: transaction.amount,
      currency: transaction.currency,
      balance_after: transaction.balance_after / 100.0,
      reference_id: transaction.reference_id,
      created_at: transaction.created_at
    }
  end

  private

  attr_reader :transaction
end
