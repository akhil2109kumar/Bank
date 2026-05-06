module RequestHelpers
  def auth_headers(token)
    {
      "Authorization" => "Bearer #{token}",
      "Content-Type" => "application/json",
      "Accept" => "application/json"
    }
  end

  def parsed_json
    response.parsed_body
  end

  def create_user!(attrs = {})
    User.create!(
      {
        name: "User",
        email: "#{SecureRandom.hex(6)}@example.test",
        api_token: SecureRandom.hex(12)
      }.merge(attrs)
    )
  end

  def create_user_with_account!(currency: "INR", balance_cents: 0)
    user = create_user!
    account = user.create_account!(currency: currency)
    account.update!(balance: balance_cents) if balance_cents.nonzero?
    [ user, account ]
  end
end
