class PostMetric < ApplicationRecord
  belongs_to :post_publication

  validates :captured_at, presence: true, uniqueness: { scope: :post_publication_id }

  before_validation :calculate_engagement_rate

  private

  def calculate_engagement_rate
    exposure = views.to_i.positive? ? views.to_i : [ reach.to_i, impressions.to_i ].max
    engagement = likes.to_i + replies.to_i + reposts.to_i + quotes.to_i + comments.to_i + saves.to_i + shares.to_i
    self.engagement_rate = exposure.positive? ? ((engagement.to_f / exposure) * 100).round(4) : 0
  end
end
