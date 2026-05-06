# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_05_06_121255) do
  create_table "accounts", force: :cascade do |t|
    t.string "account_number", null: false
    t.bigint "balance", default: 0, null: false
    t.datetime "created_at", null: false
    t.string "currency", default: "INR", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["account_number"], name: "index_accounts_on_account_number", unique: true
    t.index ["user_id"], name: "index_accounts_on_user_id"
    t.check_constraint "balance >= 0", name: "balance_non_negative"
  end

  create_table "transactions", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "amount", null: false
    t.bigint "balance_after", null: false
    t.datetime "created_at", null: false
    t.string "currency", null: false
    t.integer "kind", null: false
    t.json "metadata", null: false
    t.string "reference_id", null: false
    t.bigint "related_account_id"
    t.integer "status", default: 1, null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "reference_id", "kind"], name: "idx_transactions_idempotency", unique: true
    t.index ["account_id"], name: "index_transactions_on_account_id"
    t.index ["reference_id"], name: "index_transactions_on_reference_id"
    t.index ["related_account_id"], name: "index_transactions_on_related_account_id"
    t.check_constraint "amount > 0", name: "amount_positive"
  end

  create_table "transfers", force: :cascade do |t|
    t.bigint "amount_cents", null: false
    t.datetime "created_at", null: false
    t.string "currency", null: false
    t.bigint "from_account_id", null: false
    t.string "reference_id", null: false
    t.integer "status", default: 0, null: false
    t.bigint "to_account_id", null: false
    t.datetime "updated_at", null: false
    t.index ["from_account_id"], name: "index_transfers_on_from_account_id"
    t.index ["reference_id"], name: "index_transfers_on_reference_id", unique: true
    t.index ["to_account_id"], name: "index_transfers_on_to_account_id"
    t.check_constraint "amount_cents > 0", name: "transfer_amount_positive"
    t.check_constraint "from_account_id <> to_account_id", name: "transfer_different_accounts"
  end

  create_table "users", force: :cascade do |t|
    t.string "api_token", null: false
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["api_token"], name: "index_users_on_api_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "accounts", "users"
  add_foreign_key "transactions", "accounts"
  add_foreign_key "transfers", "accounts", column: "from_account_id"
  add_foreign_key "transfers", "accounts", column: "to_account_id"
end
