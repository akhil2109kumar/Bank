require "rails_helper"

RSpec.describe "Transactions API", type: :request do
  before do
    host! "localhost"
    @user, @account = create_user_with_account!
    @headers = auth_headers(@user.api_token)
  end

  describe "GET /accounts/me/transactions" do
    it "returns empty data when there are no transactions" do
      get "/accounts/me/transactions", headers: @headers

      expect(response).to have_http_status(:success)
      body = parsed_json
      expect(body["data"]).to eq([])
      expect(body["has_more"]).to be(false)
      expect(body["next_cursor"]).to be_nil
    end

    it "lists deposits newest first" do
      ref1 = "tx-a-#{SecureRandom.hex(4)}"
      ref2 = "tx-b-#{SecureRandom.hex(4)}"

      post "/accounts/me/deposit",
        params: { amount: "10.00", currency: "INR", idempotency_key: ref1 }.to_json,
        headers: @headers
      expect(response).to have_http_status(:created)

      post "/accounts/me/deposit",
        params: { amount: "5.00", currency: "INR", idempotency_key: ref2 }.to_json,
        headers: @headers
      expect(response).to have_http_status(:created)

      expect(@account.reload.transactions.count).to eq(2)

      get "/accounts/me/transactions", headers: @headers

      expect(response).to have_http_status(:success)
      kinds = parsed_json["data"].map { |t| t["kind"] }
      expect(kinds).to eq(%w[deposit deposit])
      ids = parsed_json["data"].map { |t| t["id"] }
      expect(ids).to eq(ids.sort.reverse)
    end

    it "respects limit and cursor" do
      3.times do |i|
        post "/accounts/me/deposit",
          params: {
            amount: "1.00",
            currency: "INR",
            idempotency_key: "page-#{i}-#{SecureRandom.hex(4)}"
          }.to_json,
          headers: @headers
        expect(response).to have_http_status(:created)
      end

      get "/accounts/me/transactions", params: { limit: 2 }, headers: @headers
      expect(response).to have_http_status(:success)
      first_page = parsed_json
      expect(first_page["data"].size).to eq(2)
      expect(first_page["has_more"]).to be(true)
      cursor = first_page["next_cursor"]
      expect(cursor).to be_present

      get "/accounts/me/transactions", params: { limit: 2, cursor: cursor }, headers: @headers
      expect(response).to have_http_status(:success)
      second_page = parsed_json
      expect(second_page["data"].size).to eq(1)
      expect(second_page["has_more"]).to be(false)
    end
  end
end
