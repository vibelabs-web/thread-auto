require "test_helper"

class PublishPostJobTest < ActiveJob::TestCase
  test "publishes scheduled post and stores metrics" do
    user = User.create!(email: "publisher@example.com", password: "password123")
    account = connect_test_account(user, platform: "threads")
    post = user.posts.create!(
      title: "Scheduled post",
      body: "A useful Threads post",
      image_url: "https://example.com/image.jpg",
      status: "scheduled",
      scheduled_at: Time.current
    )
    post.post_publications.create!(
      social_account: account,
      platform: "threads",
      status: "scheduled",
      scheduled_for: post.scheduled_at
    )

    fake_publisher = Class.new do
      def publish!(_publication)
        Meta::Publisher::Result.new(remote_post_id: "real_remote_id")
      end
    end.new
    fake_collector = Class.new do
      def collect!(_publication)
        { captured_at: Time.current.change(sec: 0), views: 100, likes: 10 }
      end
    end.new

    begin
      PublishPublicationJob.publisher_factory = -> { fake_publisher }
      CollectMetricsJob.metrics_collector_factory = -> { fake_collector }

      perform_enqueued_jobs do
        PublishPostJob.perform_now(post.id)
      end

      assert_equal "published", post.reload.status
      assert_equal "published", post.post_publications.first.status
      assert_equal "real_remote_id", post.post_publications.first.remote_post_id
      assert_equal 1, post.post_publications.first.post_metrics.count
    ensure
      PublishPublicationJob.publisher_factory = -> { Meta::Publisher.new }
      CollectMetricsJob.metrics_collector_factory = -> { Meta::MetricsCollector.new }
    end
  end
end
