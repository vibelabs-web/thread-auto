require "test_helper"

module Meta
  class FacebookOAuthTest < ActiveSupport::TestCase
    test "builds facebook instagram authorization url" do
      with_env("META_APP_ID" => "meta-app-id", "META_APP_SECRET" => "secret") do
        url = ::Meta::FacebookOAuth.new.authorization_url(callback_url: "http://example.com/accounts/instagram/callback")

        assert_includes url, "https://www.facebook.com/"
        assert_includes url, "client_id=meta-app-id"
        assert_includes url, "pages_show_list"
        assert_includes url, "instagram_content_publish"
        assert_includes url, "instagram_manage_insights"
      end
    end

    test "builds instagram login authorization url when instagram app credentials are present" do
      with_env("INSTAGRAM_APP_ID" => "instagram-app-id", "INSTAGRAM_APP_SECRET" => "secret") do
        url = ::Meta::FacebookOAuth.new.authorization_url(callback_url: "http://example.com/accounts/instagram/callback")

        assert_includes url, "https://www.instagram.com/oauth/authorize"
        assert_includes url, "client_id=instagram-app-id"
        assert_includes url, "instagram_business_basic"
        assert_includes url, "instagram_business_content_publish"
        assert_includes url, "instagram_business_manage_insights"
      end
    end

    test "builds facebook business login authorization url when config id is present" do
      with_env("META_APP_ID" => "meta-app-id", "META_APP_SECRET" => "secret", "META_LOGIN_CONFIG_ID" => "config-id") do
        url = ::Meta::FacebookOAuth.new.authorization_url(callback_url: "http://example.com/accounts/instagram/callback")

        assert_includes url, "https://www.facebook.com/"
        assert_includes url, "client_id=meta-app-id"
        assert_includes url, "config_id=config-id"
        assert_not_includes url, "instagram_business_content_publish"
      end
    end

    private

    def with_env(values)
      previous = values.keys.to_h { |key| [ key, ENV[key] ] }
      values.each { |key, value| ENV[key] = value }
      yield
    ensure
      previous.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    end
  end
end
