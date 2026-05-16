class PostPublication < ApplicationRecord
  belongs_to :post
  belongs_to :social_account
  has_many :post_metrics, dependent: :destroy
  has_many :failure_logs, dependent: :nullify

  enum :platform, { threads: "threads", instagram: "instagram" }, validate: true
  enum :status, {
    draft: "draft",
    scheduled: "scheduled",
    publishing: "publishing",
    published: "published",
    failed: "failed"
  }, validate: true

  validates :platform, presence: true, uniqueness: { scope: :post_id }
  validates :scheduled_for, presence: true, if: :scheduled?

  scope :due, -> { where(status: :scheduled).where("scheduled_for <= ?", Time.current) }

  def mark_failed!(message, code: "publisher_error")
    update!(status: :failed, error_code: code, error_message: message, locked_at: nil)
    post.update!(status: :failed, last_error: message)
  end
end
