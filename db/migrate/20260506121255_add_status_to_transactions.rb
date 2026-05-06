class AddStatusToTransactions < ActiveRecord::Migration[8.1]
  def change
    add_column :transactions, :status, :integer, default: 1, null: false
  end
end
