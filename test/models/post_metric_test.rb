require "test_helper"

class PostMetricTest < ActiveSupport::TestCase
  test "calculates engagement rate from exposure" do
    user = User.create!(email: "metric@example.com", password: "password123")
    account = connect_test_account(user, platform: "threads")
    post = user.posts.create!(title: "Metric post", body: "Body")
    publication = post.post_publications.create!(
      social_account: account,
      platform: "threads",
      status: "published",
      scheduled_for: Time.current
    )

    metric = publication.post_metrics.create!(
      captured_at: Time.current.change(sec: 0),
      views: 100,
      likes: 10,
      replies: 5
    )

    assert_equal BigDecimal("15.0"), metric.engagement_rate
  end
end
