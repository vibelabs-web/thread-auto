class FailureLog < ApplicationRecord
  belongs_to :user
  belongs_to :post, optional: true
  belongs_to :post_publication, optional: true

  enum :area, { oauth: "oauth", publishing: "publishing", metrics: "metrics", ai_report: "ai_report" }, validate: true

  validates :message, :occurred_at, presence: true

  before_validation :set_occurred_at

  private

  def set_occurred_at
    self.occurred_at ||= Time.current
  end
end
