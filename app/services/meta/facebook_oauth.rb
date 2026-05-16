module Meta
  class FacebookOAuth
    def initialize(config: Config.new, http: HttpClient.new)
      @config = config
      @http = http
    end

    def authorization_url(callback_url:, state: nil)
      config.require_instagram!
      return instagram_login_url(callback_url, state: state) if config.instagram_login_configured?
      return facebook_business_login_url(callback_url, state: state) if config.facebook_login_config_id.present?

      facebook_login_url(callback_url, state: state)
    end

    def connect_user!(user:, code:, callback_url:)
      config.require_instagram!
      return connect_user_with_instagram_login!(user: user, code: code, callback_url: callback_url) if config.instagram_login_configured?
      return connect_user_with_facebook_login!(user: user, code: code, callback_url: callback_url) if config.facebook_app_id.present?

      connect_user_with_instagram_login!(user: user, code: code, callback_url: callback_url)
    end

    private

    attr_reader :config, :http

    def instagram_login_url(callback_url, state: nil)
      query = {
        client_id: config.instagram_app_id,
        redirect_uri: callback_url,
        scope: Config::INSTAGRAM_SCOPES.join(","),
        response_type: "code",
        enable_fb_login: "0",
        force_authentication: "1"
      }
      query[:state] = state if state.present?
      "#{Config::INSTAGRAM_OAUTH_URL}?#{URI.encode_www_form(query)}"
    end

    def connect_user_with_instagram_login!(user:, code:, callback_url:)
      token = exchange_code(code, callback_url)
      long_lived_token = exchange_long_lived_token(token.fetch("access_token"))
      profile = fetch_profile(long_lived_token.fetch("access_token"))
      connect_instagram_account(user, profile, long_lived_token)
    end

    def facebook_login_url(callback_url, state: nil)
      query = {
        client_id: config.facebook_app_id,
        redirect_uri: callback_url,
        response_type: "code",
        scope: Config::FACEBOOK_INSTAGRAM_SCOPES.join(",")
      }
      query[:state] = state if state.present?
      "#{Config::FACEBOOK_DIALOG_URL}?#{URI.encode_www_form(query)}"
    end

    def facebook_business_login_url(callback_url, state: nil)
      query = {
        client_id: config.facebook_app_id,
        redirect_uri: callback_url,
        response_type: "code",
        config_id: config.facebook_login_config_id
      }
      query[:state] = state if state.present?
      "#{Config::FACEBOOK_DIALOG_URL}?#{URI.encode_www_form(query)}"
    end

    def connect_user_with_facebook_login!(user:, code:, callback_url:)
      token = exchange_facebook_code(code, callback_url)
      long_lived_token = exchange_facebook_long_lived_token(token.fetch("access_token"))
      pages = fetch_pages(long_lived_token.fetch("access_token"))
      connected = pages.filter_map { |page| connect_facebook_instagram_account(user, page, long_lived_token) }
      if connected.empty?
        raise ApiError.new("No Instagram professional account was found on connected Facebook Pages.", status: 404, payload: pages)
      end

      connected
    end

    def exchange_facebook_code(code, callback_url)
      http.get(
        "#{Config::FACEBOOK_GRAPH_BASE_URL}/oauth/access_token",
        params: {
          client_id: config.facebook_app_id,
          client_secret: config.facebook_app_secret,
          redirect_uri: callback_url,
          code: code
        }
      )
    end

    def exchange_facebook_long_lived_token(short_token)
      http.get(
        "#{Config::FACEBOOK_GRAPH_BASE_URL}/oauth/access_token",
        params: {
          grant_type: "fb_exchange_token",
          client_id: config.facebook_app_id,
          client_secret: config.facebook_app_secret,
          fb_exchange_token: short_token
        }
      )
    end

    def fetch_pages(token)
      http.get(
        "#{Config::FACEBOOK_GRAPH_BASE_URL}/me/accounts",
        params: { fields: "id,name,access_token,instagram_business_account{id,username,name}" },
        token: token
      ).fetch("data", [])
    end

    def connect_facebook_instagram_account(user, page, long_lived_token)
      instagram = page["instagram_business_account"]
      return if instagram.blank?

      account = user.social_accounts.find_or_initialize_by(
        provider: "meta",
        platform: "instagram",
        remote_account_id: instagram.fetch("id")
      )
      account.assign_attributes(
        account_name: instagram["username"] || instagram["name"] || page["name"],
        access_token: page["access_token"].presence || long_lived_token.fetch("access_token"),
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

    def exchange_code(code, callback_url)
      http.post(
        Config::INSTAGRAM_TOKEN_URL,
        params: {
          client_id: config.instagram_app_id,
          client_secret: config.instagram_app_secret,
          grant_type: "authorization_code",
          redirect_uri: callback_url,
          code: code
        }
      )
    end

    def exchange_long_lived_token(short_token)
      http.get(
        "https://graph.instagram.com/access_token",
        params: {
          grant_type: "ig_exchange_token",
          client_secret: config.instagram_app_secret,
          access_token: short_token
        }
      )
    end

    def fetch_profile(token)
      http.get(
        "#{Config::INSTAGRAM_GRAPH_BASE_URL}/me",
        params: { fields: "id,username,name" },
        token: token
      )
    end

    def connect_instagram_account(user, profile, long_lived_token)
      account = user.social_accounts.find_or_initialize_by(
        provider: "meta",
        platform: "instagram",
        remote_account_id: profile.fetch("id")
      )
      account.assign_attributes(
        account_name: profile["username"] || profile["name"] || "Instagram #{profile.fetch("id")}",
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
  end
end
