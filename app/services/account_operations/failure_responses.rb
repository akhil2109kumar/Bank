module AccountOperations
  module FailureResponses
    MAP = {
      "insufficient_funds" => [ :INSUFFICIENT_FUNDS, "Insufficient funds" ],
      "account_closed" => [ :ACCOUNT_CLOSED, "Account is closed" ],
      "source_account_closed" => [ :ACCOUNT_CLOSED, "Source account is closed" ],
      "destination_account_closed" => [ :ACCOUNT_CLOSED, "Destination account is closed" ],
      "destination_currency_mismatch" => [ :CURRENCY_MISMATCH, "Destination account currency mismatch" ]
    }.freeze

    def self.for_reason(reason)
      pair = MAP[reason]
      return [ :VALIDATION_ERROR, "Previous attempt failed" ] unless pair

      pair
    end
  end
end
