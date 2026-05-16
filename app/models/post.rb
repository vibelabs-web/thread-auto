class Post < ApplicationRecord
  belongs_to :user
  has_many :post_publications, dependent: :destroy
  has_many :post_metrics, through: :post_publications
  has_many :failure_logs, dependent: :nullify

  enum :status, {
    draft: "draft",
    scheduled: "scheduled",
    publishing: "publishing",
    published: "published",
    failed: "failed"
  }, validate: true

  validates :title, :body, presence: true
  validate :scheduled_posts_have_time
  validate :instagram_posts_have_image_url

  scope :due_for_publishing, -> { where(status: :scheduled).where("scheduled_at <= ?", Time.current) }
  scope :this_week, -> { where(created_at: Time.current.all_week) }

  def platforms
    post_publications.map(&:platform)
  end

  def engagement_total
    post_metrics.sum("likes + replies + reposts + quotes + comments + saves + shares")
  end

  private

  def scheduled_posts_have_time
    errors.add(:scheduled_at, "is required for scheduled posts") if scheduled? && scheduled_at.blank?
  end

  def instagram_posts_have_image_url
    return unless post_publications.any?(&:instagram?)

    errors.add(:image_url, "is required for Instagram posts") if image_url.blank?
  end
end
