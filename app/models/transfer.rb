class Transfer < ApplicationRecord
  belongs_to :from_account, class_name: "Account"
  belongs_to :to_account, class_name: "Account"

  enum :status, { pending: 0, completed: 1, failed: 2 }

  validates :amount_cents, numericality: { greater_than: 0, only_integer: true }
  validates :currency, presence: true
  validates :reference_id, presence: true, uniqueness: true
  validate  :accounts_must_differ

  private

  def accounts_must_differ
    errors.add(:to_account_id, "must differ from source account") if from_account_id == to_account_id
  end
end
