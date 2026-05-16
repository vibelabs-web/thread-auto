module Meta
  class ApiError < StandardError
    attr_reader :status, :payload

    def initialize(message, status:, payload:)
      super(message)
      @status = status
      @payload = payload
    end
  end
end
