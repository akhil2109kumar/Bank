class CreateAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :accounts do |t|
      t.references :user, null: false, foreign_key: true
      t.bigint :balance, null: false, default: 0
      t.string :currency, null: false, default: "INR"
      t.integer :status, null: false, default: 0
      t.string :account_number, null: false

      t.timestamps
    end

    add_index :accounts, :account_number, unique: true

    add_check_constraint :accounts, "balance >= 0", name: "balance_non_negative"
  end
end
