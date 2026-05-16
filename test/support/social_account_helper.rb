module SocialAccountHelper
  def connect_test_account(user, platform:)
    user.social_accounts.create!(
      provider: "meta",
      platform: platform,
      account_name: "#{platform} account",
      remote_account_id: "#{platform}_123",
      access_token: "#{platform}_token",
      refresh_token: "#{platform}_refresh",
      token_expires_at: 30.days.from_now,
      connected_at: Time.current,
      status: "connected"
    )
  end
end
