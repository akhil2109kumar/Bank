class CreateTransactions < ActiveRecord::Migration[8.1]
  def change
    create_table :transactions do |t|
      t.references :account, null: false, foreign_key: true
      t.integer :kind, null: false
      t.bigint :amount, null: false
      t.string :currency, null: false
      t.string :reference_id, null: false
      t.bigint :related_account_id
      t.bigint :balance_after, null: false
      t.json :metadata, null: false

      t.timestamps
    end

    add_index :transactions, %i[account_id reference_id kind], unique: true,
              name: "idx_transactions_idempotency"
    add_index :transactions, :reference_id
    add_index :transactions, :related_account_id

    add_check_constraint :transactions, "amount > 0", name: "amount_positive"
  end
end
