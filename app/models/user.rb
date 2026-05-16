class User < ApplicationRecord
  has_secure_password

  has_many :social_accounts, dependent: :destroy
  has_many :posts, dependent: :destroy
  has_many :ai_reports, dependent: :destroy
  has_many :failure_logs, dependent: :destroy

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
end
