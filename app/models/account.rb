class Account < ApplicationRecord
  belongs_to :user
  has_many :transactions, dependent: :restrict_with_error

  enum :status, { open: 0, closed: 1 }

  before_validation :generate_account_number, on: :create

  validates :balance, numericality: { greater_than_or_equal_to: 0, only_integer: true }
  validates :currency, presence: true, length: { is: 3 }
  validates :account_number, presence: true, uniqueness: true
  validates :user_id, uniqueness: true

  def balance_display
    balance / 100.0
  end

  private

  def generate_account_number
    return if account_number.present?

    loop do
      number = "AC#{SecureRandom.random_number(10**10).to_s.rjust(10, "0")}"
      unless Account.exists?(account_number: number)
        self.account_number = number
        break
      end
    end
  end
end
