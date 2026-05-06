SEED_USERS = [
  { name: "Alice Kumar",   email: "alice@bank.test",   api_token: "token_alice_00000001" },
  { name: "Bob Sharma",    email: "bob@bank.test",     api_token: "token_bob_000000002" },
  { name: "Carol Singh",   email: "carol@bank.test",   api_token: "token_carol_0000003" },
  { name: "Dave Patel",    email: "dave@bank.test",    api_token: "token_dave_00000004" },
  { name: "Eve Nair",      email: "eve@bank.test",     api_token: "token_eve_000000005" }
].freeze

SEED_USERS.each do |attrs|
  user = User.find_or_initialize_by(email: attrs[:email])
  user.assign_attributes(name: attrs[:name], api_token: attrs[:api_token])
  user.save!
end

puts "\nDone. #{User.count} users."
