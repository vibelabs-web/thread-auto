require "net/http"

module Meta
  class HttpClient
    def get(url, params: {}, token: nil)
      request(:get, url, params: params, token: token)
    end

    def post(url, params: {}, token: nil)
      request(:post, url, params: params, token: token)
    end

    private

    def request(method, url, params:, token:)
      uri = URI(url)
      query_params = params.compact
      query_params[:access_token] = token if token.present?

      response =
        if method == :get
          uri.query = URI.encode_www_form(query_params)
          Net::HTTP.get_response(uri)
        else
          Net::HTTP.post_form(uri, query_params)
        end

      payload = parse_json(response.body)
      return payload if response.is_a?(Net::HTTPSuccess)

      message = payload.dig("error", "message") || response.message
      raise ApiError.new(message, status: response.code.to_i, payload: payload)
    end

    def parse_json(body)
      JSON.parse(body.presence || "{}")
    rescue JSON::ParserError
      { "raw" => body }
    end
  end
end
