Rails.application.routes.draw do
  get "/health", to: proc { [ 200, { "Content-Type" => "application/json" }, [ '{"status":"ok"}' ] ] }

  scope "/accounts/me" do
    get "/", to: "accounts#show"
    post "/open",        to: "accounts#open"
    post "/close",       to: "accounts#close"
    post "/deposit",     to: "accounts#deposit"
    post "/withdraw",    to: "accounts#withdraw"
    post "/transfer",    to: "accounts#transfer"
    get "/transactions", to: "transactions#index"
  end
end
