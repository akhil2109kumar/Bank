class TransferPresenter
  def initialize(transfer)
    @transfer = transfer
  end

  def as_json(*)
    {
      reference_id: transfer.reference_id,
      amount: transfer.amount_cents / 100.0,
      amount_cents: transfer.amount_cents,
      currency: transfer.currency,
      status: transfer.status,
      from_account_id: transfer.from_account_id,
      to_account_id: transfer.to_account_id,
      created_at: transfer.created_at
    }
  end

  private

  attr_reader :transfer
end
