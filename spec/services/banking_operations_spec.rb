require "rails_helper"

RSpec.describe "Banking operations" do
  before do
    @user = User.create!(
      name: "T",
      email: "t#{SecureRandom.hex(4)}@example.test",
      api_token: SecureRandom.hex(8)
    )
    @account = @user.create_account!(currency: "INR")
  end

  describe "AccountOperations::Deposit" do
    it "persists a completed transaction" do
      result = AccountOperations::Deposit.call(
        account: @account,
        amount_cents: 100,
        currency: "INR",
        idempotency_key: "dep-#{SecureRandom.hex(4)}"
      )

      expect(result).to be_success
      expect(result.value.status).to eq("completed")
    end

    it "returns duplicate request on repeated idempotency key" do
      ref = "dep-idem-#{SecureRandom.hex(4)}"
      AccountOperations::Deposit.call(
        account: @account,
        amount_cents: 50,
        currency: "INR",
        idempotency_key: ref
      )

      second = AccountOperations::Deposit.call(
        account: @account,
        amount_cents: 50,
        currency: "INR",
        idempotency_key: ref
      )

      expect(second).not_to be_success
      expect(second.error).to eq(:DUPLICATE_REQUEST)
    end
  end

  describe "AccountOperations::Withdraw" do
    it "persists failed transaction when insufficient funds" do
      ref = "wd-fail-#{SecureRandom.hex(4)}"
      result = AccountOperations::Withdraw.call(
        account: @account.reload,
        amount_cents: 999_99_00,
        currency: "INR",
        idempotency_key: ref
      )

      expect(result).not_to be_success
      expect(result.error).to eq(:INSUFFICIENT_FUNDS)

      txn = Transaction.find_by(account_id: @account.id, reference_id: ref, kind: :withdraw)
      expect(txn).to be_present
      expect(txn.status).to eq("failed")
      expect(txn.metadata["failure_reason"]).to eq("insufficient_funds")
      expect(txn.balance_after).to eq(@account.reload.balance)
    end

    it "replays failed outcome for same idempotency key" do
      ref = "wd-idem-#{SecureRandom.hex(4)}"
      2.times do
        result = AccountOperations::Withdraw.call(
          account: @account.reload,
          amount_cents: 500,
          currency: "INR",
          idempotency_key: ref
        )
        expect(result).not_to be_success
        expect(result.error).to eq(:INSUFFICIENT_FUNDS)
      end

      expect(
        Transaction.where(account_id: @account.id, reference_id: ref, kind: :withdraw).count
      ).to eq(1)
    end
  end

  describe "AccountOperations::Transfer" do
    it "persists failed transfer and source transaction when insufficient funds" do
      dest_user = User.create!(
        name: "Dest",
        email: "d#{SecureRandom.hex(4)}@example.test",
        api_token: SecureRandom.hex(8)
      )
      dest = dest_user.create_account!(currency: "INR")
      ref = "xf-fail-#{SecureRandom.hex(4)}"

      result = AccountOperations::Transfer.call(
        from_account: @account.reload,
        to_account_number: dest.account_number,
        amount_cents: 10_000,
        currency: "INR",
        idempotency_key: ref
      )

      expect(result).not_to be_success
      expect(result.error).to eq(:INSUFFICIENT_FUNDS)

      tr = Transfer.find_by(reference_id: ref)
      expect(tr).to be_present
      expect(tr.status).to eq("failed")

      src_txn = Transaction.find_by(account_id: @account.id, reference_id: ref, kind: :transfer_out)
      expect(src_txn).to be_present
      expect(src_txn.status).to eq("failed")
      expect(src_txn.metadata["failure_reason"]).to eq("insufficient_funds")

      expect(Transaction.find_by(account_id: dest.id, reference_id: ref, kind: :transfer_in)).to be_nil
    end

    it "completes transfer and updates balances" do
      dest_user = User.create!(
        name: "Dest2",
        email: "d2#{SecureRandom.hex(4)}@example.test",
        api_token: SecureRandom.hex(8)
      )
      dest = dest_user.create_account!(currency: "INR")
      @account.update!(balance: 5_000)

      ref = "xf-ok-#{SecureRandom.hex(4)}"
      result = AccountOperations::Transfer.call(
        from_account: @account.reload,
        to_account_number: dest.account_number,
        amount_cents: 1_000,
        currency: "INR",
        idempotency_key: ref
      )

      expect(result).to be_success
      expect(result.value.status).to eq("completed")

      expect(@account.reload.balance).to eq(4_000)
      expect(dest.reload.balance).to eq(1_000)
    end
  end

  describe "TransferPresenter" do
    it "exposes failed status" do
      other = User.create!(
        name: "O",
        email: "o#{SecureRandom.hex(4)}@example.test",
        api_token: SecureRandom.hex(8)
      )
      dest = other.create_account!(currency: "INR")

      transfer = Transfer.create!(
        from_account_id: @account.id,
        to_account_id: dest.id,
        amount_cents: 100,
        currency: "INR",
        reference_id: "fail-ref-#{SecureRandom.hex(4)}",
        status: :failed
      )

      payload = TransferPresenter.new(transfer).as_json
      expect(payload[:status]).to eq("failed")
    end
  end

  describe "TransactionPresenter" do
    it "includes failure_reason for failed transactions" do
      ref = "declined-#{SecureRandom.hex(4)}"
      txn = @account.transactions.create!(
        kind: :withdraw,
        status: :failed,
        amount: 50,
        currency: "INR",
        reference_id: ref,
        balance_after: @account.balance,
        metadata: { "failure_reason" => "insufficient_funds" }
      )

      payload = TransactionPresenter.new(txn).as_json
      expect(payload[:status]).to eq("failed")
      expect(payload[:failure_reason]).to eq("insufficient_funds")
    end
  end
end
