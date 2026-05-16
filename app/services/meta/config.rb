module Meta
  class Config
    FACEBOOK_GRAPH_VERSION = ENV.fetch("META_GRAPH_VERSION", "v24.0")
    FACEBOOK_GRAPH_BASE_URL = "https://graph.facebook.com/#{FACEBOOK_GRAPH_VERSION}"
    FACEBOOK_DIALOG_URL = "https://www.facebook.com/#{FACEBOOK_GRAPH_VERSION}/dialog/oauth"
    INSTAGRAM_GRAPH_BASE_URL = "https://graph.instagram.com/#{FACEBOOK_GRAPH_VERSION}"
    INSTAGRAM_OAUTH_URL = "https://www.instagram.com/oauth/authorize"
    INSTAGRAM_TOKEN_URL = "https://api.instagram.com/oauth/access_token"
    THREADS_GRAPH_BASE_URL = "https://graph.threads.net/v1.0"
    THREADS_OAUTH_URL = "https://threads.net/oauth/authorize"

    INSTAGRAM_SCOPES = %w[
      instagram_business_basic
      instagram_business_content_publish
      instagram_business_manage_insights
    ].freeze

    FACEBOOK_INSTAGRAM_SCOPES = %w[
      pages_show_list
      pages_read_engagement
      instagram_basic
      instagram_content_publish
      instagram_manage_insights
    ].freeze

    THREADS_SCOPES = %w[
      threads_basic
      threads_content_publish
      threads_manage_insights
    ].freeze

    def facebook_app_id = ENV["META_APP_ID"]
    def facebook_app_secret = ENV["META_APP_SECRET"]
    def facebook_login_config_id = ENV["META_LOGIN_CONFIG_ID"]
    def instagram_login_configured? = ENV["INSTAGRAM_APP_ID"].present? && ENV["INSTAGRAM_APP_SECRET"].present?
    def instagram_app_id = ENV["INSTAGRAM_APP_ID"] || facebook_app_id
    def instagram_app_secret = ENV["INSTAGRAM_APP_SECRET"] || facebook_app_secret
    def threads_app_id = ENV["THREADS_APP_ID"] || facebook_app_id
    def threads_app_secret = ENV["THREADS_APP_SECRET"] || facebook_app_secret

    def instagram_ready?
      return true if instagram_login_configured?

      if facebook_login_config_id.present?
        facebook_app_id.present? && facebook_app_secret.present?
      else
        (facebook_app_id.present? && facebook_app_secret.present?) ||
          (instagram_app_id.present? && instagram_app_secret.present?)
      end
    end

    def threads_ready?
      threads_app_id.present? && threads_app_secret.present?
    end

    def require_instagram!
      return if instagram_ready?

      raise ConfigurationError, "Set INSTAGRAM_APP_ID/INSTAGRAM_APP_SECRET or META_APP_ID/META_APP_SECRET before connecting Instagram."
    end

    def require_threads!
      return if threads_ready?

      raise ConfigurationError, "Set THREADS_APP_ID/THREADS_APP_SECRET or META_APP_ID/META_APP_SECRET before connecting Threads."
    end
  end
end
