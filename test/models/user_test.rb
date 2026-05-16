require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "normalizes email and authenticates" do
    user = User.create!(
      name: "Editor",
      email: " EDITOR@example.COM ",
      password: "password123",
      password_confirmation: "password123"
    )

    assert_equal "editor@example.com", user.email
    assert user.authenticate("password123")
  end
end
