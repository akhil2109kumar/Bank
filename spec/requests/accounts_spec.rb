require "rails_helper"

RSpec.describe "Accounts API", type: :request do
  before { host! "localhost" }

  describe "GET /health" do
    it "returns ok without authentication" do
      get "/health"
      expect(response).to have_http_status(:success)
      expect(parsed_json["status"]).to eq("ok")
    end
  end

  describe "GET /accounts/me" do
    it "returns unauthorized without token" do
      get "/accounts/me"
      expect(response).to have_http_status(:unauthorized)
      expect(parsed_json.dig("error", "code")).to eq("UNAUTHORIZED")
    end

    it "returns not found when user has no account" do
      user = create_user!
      get "/accounts/me", headers: auth_headers(user.api_token)
      expect(response).to have_http_status(:not_found)
      expect(parsed_json.dig("error", "code")).to eq("NOT_FOUND")
    end

    it "returns account after open" do
      user = create_user!

      post "/accounts/me/open",
        params: { currency: "INR" }.to_json,
        headers: auth_headers(user.api_token)

      expect(response).to have_http_status(:created)
      body = parsed_json
      expect(body["currency"]).to eq("INR")
      expect(body["account_number"]).to be_present

      get "/accounts/me", headers: auth_headers(user.api_token)
      expect(response).to have_http_status(:success)
      expect(parsed_json["account_number"]).to eq(body["account_number"])
    end
  end

  describe "POST /accounts/me/open" do
    it "returns validation error when account already exists" do
      user, = create_user_with_account!

      post "/accounts/me/open",
        params: { currency: "INR" }.to_json,
        headers: auth_headers(user.api_token)

      expect(response).to have_http_status(422)
      expect(parsed_json.dig("error", "code")).to eq("VALIDATION_ERROR")
    end
  end

  describe "POST /accounts/me/deposit" do
    it "increases balance and returns completed transaction" do
      user, account = create_user_with_account!

      post "/accounts/me/deposit",
        params: {
          amount: "100.50",
          currency: "INR",
          idempotency_key: "dep-api-#{SecureRandom.hex(4)}"
        }.to_json,
        headers: auth_headers(user.api_token)

      expect(response).to have_http_status(:created)
      txn = parsed_json
      expect(txn["status"]).to eq("completed")
      expect(txn["kind"]).to eq("deposit")

      account.reload
      expect(account.balance).to eq(100_50)
    end
  end

  describe "POST /accounts/me/withdraw" do
    it "returns unprocessable when insufficient funds" do
      user, = create_user_with_account!

      post "/accounts/me/withdraw",
        params: {
          amount: "50.00",
          currency: "INR",
          idempotency_key: "wd-api-#{SecureRandom.hex(4)}"
        }.to_json,
        headers: auth_headers(user.api_token)

      expect(response).to have_http_status(422)
      expect(parsed_json.dig("error", "code")).to eq("INSUFFICIENT_FUNDS")
    end
  end

  describe "POST /accounts/me/close" do
    it "blocks subsequent deposit on closed account" do
      user, = create_user_with_account!

      post "/accounts/me/close",
        params: {}.to_json,
        headers: auth_headers(user.api_token)

      expect(response).to have_http_status(:success)

      post "/accounts/me/deposit",
        params: {
          amount: "10.00",
          currency: "INR",
          idempotency_key: "closed-dep-#{SecureRandom.hex(4)}"
        }.to_json,
        headers: auth_headers(user.api_token)

      expect(response).to have_http_status(422)
      expect(parsed_json.dig("error", "code")).to eq("ACCOUNT_CLOSED")
    end
  end

  describe "POST /accounts/me/transfer" do
    it "returns created when funds are available" do
      user_a, acct_a = create_user_with_account!(balance_cents: 10_000)
      _user_b, acct_b = create_user_with_account!

      post "/accounts/me/transfer",
        params: {
          to_account_number: acct_b.account_number,
          amount: "25.00",
          currency: "INR",
          idempotency_key: "xf-api-#{SecureRandom.hex(4)}"
        }.to_json,
        headers: auth_headers(user_a.api_token)

      expect(response).to have_http_status(:created)
      body = parsed_json
      expect(body["status"]).to eq("completed")
      expect(body["from_account_id"]).to eq(acct_a.id)
      expect(body["to_account_id"]).to eq(acct_b.id)

      expect(acct_a.reload.balance).to eq(10_000 - 2_500)
      expect(acct_b.reload.balance).to eq(2_500)
    end

    it "returns not found for unknown destination account number" do
      user, = create_user_with_account!(balance_cents: 1_000)

      post "/accounts/me/transfer",
        params: {
          to_account_number: "AC0000000000",
          amount: "1.00",
          currency: "INR",
          idempotency_key: "nf-#{SecureRandom.hex(4)}"
        }.to_json,
        headers: auth_headers(user.api_token)

      expect(response).to have_http_status(:not_found)
      expect(parsed_json.dig("error", "code")).to eq("NOT_FOUND")
    end
  end
end
