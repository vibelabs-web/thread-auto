require "test_helper"

class MvpFlowTest < ActionDispatch::IntegrationTest
  test "user can connect accounts, publish, view analytics, and generate report" do
    post registration_path, params: {
      user: {
        name: "MVP Editor",
        email: "flow@example.com",
        password: "password123",
        password_confirmation: "password123"
      }
    }
    follow_redirect!
    assert_response :success
    assert_select "h1", "Dashboard"

    user = User.find_by!(email: "flow@example.com")
    connect_test_account(user, platform: "threads")
    connect_test_account(user, platform: "instagram")

    get accounts_path
    assert_response :success
    assert_select "td", "threads account"
    assert_select "td", "instagram account"

    post posts_path, params: {
      commit_action: "schedule",
      platforms: [ "threads", "instagram" ],
      post: {
        title: "First scheduled idea",
        body: "A practical Threads draft for the MVP.",
        instagram_caption: "A practical Instagram caption for the MVP.",
        image_url: "https://example.com/image.jpg",
        scheduled_at: 1.hour.from_now
      }
    }
    follow_redirect!
    assert_response :success
    assert_select ".badge", text: "scheduled"

    get analytics_path
    assert_response :success
    assert_select "h2", "Recent metric snapshots"

    post ai_reports_path, params: { report_type: "weekly" }
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Next Content Ideas"
  end
end
