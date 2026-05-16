class SocialAccount < ApplicationRecord
  belongs_to :user
  has_many :post_publications, dependent: :restrict_with_error

  encrypts :access_token
  encrypts :refresh_token

  enum :platform, { threads: "threads", instagram: "instagram", meta: "meta" }, validate: true
  enum :status, { connected: "connected", expired: "expired", disconnected: "disconnected", failed: "failed" }, validate: true

  validates :provider, :platform, :account_name, :remote_account_id, presence: true

  scope :active, -> { where(status: :connected, disconnected_at: nil) }

  def connected?
    status == "connected" && disconnected_at.blank?
  end
end
