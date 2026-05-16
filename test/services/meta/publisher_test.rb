require "test_helper"

module Meta
  class PublisherTest < ActiveSupport::TestCase
    FakeHttp = Data.define(:calls) do
      def post(url, params:, token:)
        calls << { url: url, params: params, token: token }
        return { "id" => "container_id" } if url.end_with?("/threads") || url.end_with?("/media")

        { "id" => "published_id" }
      end
    end

    test "publishes threads text through container and publish endpoints" do
      user = User.create!(email: "threads-publish@example.com", password: "password123")
      account = connect_test_account(user, platform: "threads")
      post = user.posts.create!(title: "Threads", body: "Real API text")
      publication = post.post_publications.create!(social_account: account, platform: "threads", status: "scheduled", scheduled_for: Time.current)
      calls = []

      result = ::Meta::Publisher.new(http: FakeHttp.new(calls)).publish!(publication)

      assert_equal "published_id", result.remote_post_id
      assert_equal 2, calls.size
      assert_match %r{/threads$}, calls.first[:url]
      assert_equal "TEXT", calls.first[:params][:media_type]
      assert_match %r{/threads_publish$}, calls.second[:url]
    end

    test "publishes instagram image through media and media_publish endpoints" do
      user = User.create!(email: "instagram-publish@example.com", password: "password123")
      account = connect_test_account(user, platform: "instagram")
      post = user.posts.create!(title: "Instagram", body: "Caption", image_url: "https://example.com/image.jpg")
      publication = post.post_publications.create!(social_account: account, platform: "instagram", status: "scheduled", scheduled_for: Time.current)
      calls = []

      result = ::Meta::Publisher.new(http: FakeHttp.new(calls)).publish!(publication)

      assert_equal "published_id", result.remote_post_id
      assert_equal 2, calls.size
      assert_match %r{/media$}, calls.first[:url]
      assert_equal "https://example.com/image.jpg", calls.first[:params][:image_url]
      assert_match %r{/media_publish$}, calls.second[:url]
    end
  end
end
