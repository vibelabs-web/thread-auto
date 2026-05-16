class AiReport < ApplicationRecord
  belongs_to :user

  enum :report_type, { weekly: "weekly", monthly: "monthly", platform: "platform", ideas: "ideas" }, validate: true
  enum :status, { generated: "generated", failed: "failed" }, validate: true

  validates :title, :body, :period_start, :period_end, presence: true
end
