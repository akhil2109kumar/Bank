class AccountPresenter
  def initialize(account)
    @account = account
  end

  def as_json(*)
    {
      account_number: account.account_number,
      balance: account.balance_display,
      balance_cents: account.balance,
      currency: account.currency,
      status: account.status,
      owner: account.user.name
    }
  end

  private

  attr_reader :account
end
