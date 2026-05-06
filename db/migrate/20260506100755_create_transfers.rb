class CreateTransfers < ActiveRecord::Migration[8.1]
  def change
    create_table :transfers do |t|
      t.bigint :from_account_id, null: false
      t.bigint :to_account_id, null: false
      t.bigint :amount_cents, null: false
      t.string :currency, null: false
      t.integer :status, null: false, default: 0
      t.string :reference_id, null: false

      t.timestamps
    end

    add_index :transfers, :reference_id, unique: true
    add_index :transfers, :from_account_id
    add_index :transfers, :to_account_id

    add_foreign_key :transfers, :accounts, column: :from_account_id
    add_foreign_key :transfers, :accounts, column: :to_account_id
    add_check_constraint :transfers, "amount_cents > 0", name: "transfer_amount_positive"
    add_check_constraint :transfers, "from_account_id <> to_account_id", name: "transfer_different_accounts"
  end
end
