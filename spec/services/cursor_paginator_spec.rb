require "rails_helper"

RSpec.describe CursorPaginator do
  before do
    @user = User.create!(
      name: "Paginate",
      email: "#{SecureRandom.hex(4)}@example.test",
      api_token: SecureRandom.hex(8)
    )
    @account = @user.create_account!(currency: "INR")
  end

  it "limits page size and sets next_cursor when more rows exist" do
    ids = 3.times.map do |i|
      @account.transactions.create!(
        kind: :deposit,
        status: :completed,
        amount: 100,
        currency: "INR",
        reference_id: "p-#{i}-#{SecureRandom.hex(4)}",
        balance_after: (i + 1) * 100
      ).id
    end

    scope = @account.transactions.order(id: :desc)
    result = described_class.call(scope: scope, cursor: nil, limit: 2)

    expect(result.records.size).to eq(2)
    expect(result.has_more).to be(true)
    sorted = ids.sort
    expect(result.next_cursor).to eq(sorted[-2].to_s)
  end

  it "returns older rows after cursor" do
    low_id = @account.transactions.create!(
      kind: :deposit,
      status: :completed,
      amount: 100,
      currency: "INR",
      reference_id: "old-#{SecureRandom.hex(4)}",
      balance_after: 100
    ).id

    high_id = @account.transactions.create!(
      kind: :deposit,
      status: :completed,
      amount: 100,
      currency: "INR",
      reference_id: "new-#{SecureRandom.hex(4)}",
      balance_after: 200
    ).id

    scope = @account.transactions.order(id: :desc)
    result = described_class.call(scope: scope, cursor: high_id.to_s, limit: 10)

    expect(result.records.size).to eq(1)
    expect(result.records.first.id).to eq(low_id)
    expect(result.has_more).to be(false)
  end

  it "treats explicit zero limit as at least one row" do
    @account.transactions.create!(
      kind: :deposit,
      status: :completed,
      amount: 100,
      currency: "INR",
      reference_id: "zero-limit-#{SecureRandom.hex(4)}",
      balance_after: 100
    )

    result = described_class.call(
      scope: @account.transactions.order(id: :desc),
      cursor: nil,
      limit: 0
    )

    expect(result.records.size).to eq(1)
  end
end
