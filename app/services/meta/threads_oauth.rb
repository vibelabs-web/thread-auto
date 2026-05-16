module Meta
  class ThreadsOAuth
    def initialize(config: Config.new, http: HttpClient.new)
      @config = config
      @http = http
    end

    def authorization_url(callback_url:, state: nil)
      config.require_threads!
      query = {
        client_id: config.threads_app_id,
        redirect_uri: callback_url,
        scope: Config::THREADS_SCOPES.join(","),
        response_type: "code"
      }
      query[:state] = state if state.present?
      "#{Config::THREADS_OAUTH_URL}?#{URI.encode_www_form(query)}"
    end

    def connect_user!(user:, code:, callback_url:)
      config.require_threads!
      short_token = exchange_code(code, callback_url)
      long_lived_token = exchange_long_lived_token(short_token.fetch("access_token"))
      profile = fetch_profile(long_lived_token.fetch("access_token"))

      account = user.social_accounts.find_or_initialize_by(
        provider: "meta",
        platform: "threads",
        remote_account_id: profile.fetch("id")
      )
      account.assign_attributes(
        account_name: profile["username"] || "Threads #{profile.fetch("id")}",
        access_token: long_lived_token.fetch("access_token"),
        refresh_token: long_lived_token.fetch("access_token"),
        token_expires_at: long_lived_token["expires_in"].to_i.seconds.from_now,
        connected_at: Time.current,
        disconnected_at: nil,
        status: "connected",
        last_error: nil
      )
      account.save!
      account
    end

    private

    attr_reader :config, :http

    def exchange_code(code, callback_url)
      http.post(
        "#{Config::THREADS_GRAPH_BASE_URL}/oauth/access_token",
        params: {
          client_id: config.threads_app_id,
          client_secret: config.threads_app_secret,
          grant_type: "authorization_code",
          redirect_uri: callback_url,
          code: code
        }
      )
    end

    def exchange_long_lived_token(short_token)
      http.get(
        "#{Config::THREADS_GRAPH_BASE_URL}/access_token",
        params: {
          grant_type: "th_exchange_token",
          client_secret: config.threads_app_secret,
          access_token: short_token
        }
      )
    end

    def fetch_profile(token)
      http.get(
        "#{Config::THREADS_GRAPH_BASE_URL}/me",
        params: { fields: "id,username,name" },
        token: token
      )
    end
  end
end
