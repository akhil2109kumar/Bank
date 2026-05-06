class Transaction < ApplicationRecord
  belongs_to :account

  after_initialize do
    self.metadata ||= {}
  end

  enum :kind, { deposit: 0, withdraw: 1, transfer_out: 2, transfer_in: 3 }
  enum :status, { pending: 0, completed: 1, failed: 2 }

  validates :amount, numericality: { greater_than: 0, only_integer: true }
  validates :currency, presence: true, length: { is: 3 }
  validates :reference_id, presence: true
  validates :balance_after, numericality: { greater_than_or_equal_to: 0, only_integer: true }

  before_update { raise ActiveRecord::ReadOnlyRecord, "Transactions are immutable" }
  before_destroy { raise ActiveRecord::ReadOnlyRecord, "Transactions cannot be deleted" }
end
