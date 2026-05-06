class User < ApplicationRecord
  has_one :account, dependent: :restrict_with_error

  before_create :generate_api_token

  validates :name, presence: true
  validates :email, presence: true, uniqueness: { case_sensitive: false },
                    format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :api_token, presence: true, uniqueness: true

  private

  def generate_api_token
    self.api_token ||= SecureRandom.hex(24)
  end
end
