module AccountOperations
  class Result
    attr_reader :value, :error, :message

    def self.ok(value)
      new(success: true, value: value)
    end

    def self.fail(error, message)
      new(success: false, error: error, message: message)
    end

    def success? = @success
    def failure? = !@success

    private

    def initialize(success:, value: nil, error: nil, message: nil)
      @success = success
      @value = value
      @error = error
      @message = message
    end
  end
end
