require "rails_helper"

RSpec.describe "AccountOperations concurrency", :account_race do
  # Each thread must use its own checkout from the pool so locks don’t share one connection.
  def withdraw_in_pool(account_id, amount_cents, reference_id)
    ActiveRecord::Base.connection_pool.with_connection do
      AccountOperations::Withdraw.call(
        account: Account.find(account_id),
        amount_cents: amount_cents,
        currency: "INR",
        idempotency_key: reference_id
      )
    end
  end

  def transfer_in_pool(from_account_id, to_account_number, amount_cents, reference_id)
    ActiveRecord::Base.connection_pool.with_connection do
      AccountOperations::Transfer.call(
        from_account: Account.find(from_account_id),
        to_account_number: to_account_number,
        amount_cents: amount_cents,
        currency: "INR",
        idempotency_key: reference_id
      )
    end
  end

  describe "concurrent withdraws" do
    it "never yields negative balance and preserves cents accounting" do
      user = User.create!(
        name: "Race WD",
        email: "race-wd-#{SecureRandom.hex(4)}@example.test",
        api_token: SecureRandom.hex(8)
      )
      account = user.create_account!(currency: "INR")
      initial_cents = 80_000
      account.update!(balance: initial_cents)

      chunk = 2_000
      thread_count = 40
      threads = thread_count.times.map do |i|
        Thread.new do
          withdraw_in_pool(
            account.id,
            chunk,
            "race-withdraw-#{i}-#{SecureRandom.hex(4)}"
          )
        end
      end
      threads.each(&:join)

      account.reload
      debited = Transaction.where(account_id: account.id, kind: :withdraw, status: :completed)
        .where("reference_id LIKE ?", "race-withdraw-%")
        .sum(:amount)

      expect(account.balance).to be >= 0
      expect(account.balance + debited).to eq(initial_cents)
      expect(debited).to be <= initial_cents
    end
  end

  describe "concurrent transfers from one account" do
    it "conserves total balance across the two accounts" do
      user_a = User.create!(
        name: "Race A",
        email: "race-a-#{SecureRandom.hex(4)}@example.test",
        api_token: SecureRandom.hex(8)
      )
      user_b = User.create!(
        name: "Race B",
        email: "race-b-#{SecureRandom.hex(4)}@example.test",
        api_token: SecureRandom.hex(8)
      )
      acct_a = user_a.create_account!(currency: "INR")
      acct_b = user_b.create_account!(currency: "INR")
      acct_a.update!(balance: 60_000)
      acct_b.update!(balance: 10_000)

      sum_before = acct_a.balance + acct_b.balance

      chunk = 3_000
      attempts = 25
      threads = attempts.times.map do |i|
        Thread.new do
          transfer_in_pool(
            acct_a.id,
            acct_b.account_number,
            chunk,
            "race-xfer-#{i}-#{SecureRandom.hex(4)}"
          )
        end
      end
      threads.each(&:join)

      acct_a.reload
      acct_b.reload
      expect(acct_a.balance + acct_b.balance).to eq(sum_before)
      expect(acct_a.balance).to be >= 0
      expect(acct_b.balance).to be >= 0
    end
  end

  describe "concurrent opposing transfers (deadlock stress)" do
    it "conserves combined balance between two accounts" do
      user_a = User.create!(
        name: "Opp A",
        email: "opp-a-#{SecureRandom.hex(4)}@example.test",
        api_token: SecureRandom.hex(8)
      )
      user_b = User.create!(
        name: "Opp B",
        email: "opp-b-#{SecureRandom.hex(4)}@example.test",
        api_token: SecureRandom.hex(8)
      )
      acct_a = user_a.create_account!(currency: "INR")
      acct_b = user_b.create_account!(currency: "INR")
      acct_a.update!(balance: 50_000)
      acct_b.update!(balance: 50_000)

      sum_before = acct_a.balance + acct_b.balance

      iterations = 15
      threads = iterations.times.flat_map do |i|
        [
          Thread.new do
            transfer_in_pool(acct_a.id, acct_b.account_number, 2_000, "opp-ab-#{i}-#{SecureRandom.hex(4)}")
          end,
          Thread.new do
            transfer_in_pool(acct_b.id, acct_a.account_number, 2_000, "opp-ba-#{i}-#{SecureRandom.hex(4)}")
          end
        ]
      end
      threads.each(&:join)

      acct_a.reload
      acct_b.reload
      expect(acct_a.balance + acct_b.balance).to eq(sum_before)
      expect(acct_a.balance).to be >= 0
      expect(acct_b.balance).to be >= 0
    end
  end
end
