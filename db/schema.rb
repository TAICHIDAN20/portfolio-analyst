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

ActiveRecord::Schema[8.1].define(version: 2026_12_10_130001) do
  create_table "ai_messages", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "portfolio_id"
    t.string "sender_role", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["portfolio_id"], name: "index_ai_messages_on_portfolio_id"
    t.index ["user_id", "created_at"], name: "index_ai_messages_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_ai_messages_on_user_id"
  end

  create_table "ai_reports", force: :cascade do |t|
    t.integer "portfolio_id", null: false
    t.integer "risk_score", null: false
    t.integer "diversification_score", null: false
    t.text "recommendation", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["portfolio_id"], name: "index_ai_reports_on_portfolio_id"
  end

  create_table "holdings", force: :cascade do |t|
    t.integer "portfolio_id", null: false
    t.string "coin_symbol", null: false
    t.decimal "quantity", precision: 18, scale: 8, null: false
    t.decimal "purchase_price", precision: 18, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coin_symbol"], name: "index_holdings_on_coin_symbol"
    t.index ["portfolio_id"], name: "index_holdings_on_portfolio_id"
  end

  create_table "organizations", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_organizations_on_name", unique: true
  end

  create_table "portfolios", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_portfolios_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_portfolios_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "role", default: "investor", null: false
    t.integer "organization_id", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["organization_id"], name: "index_users_on_organization_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["role"], name: "index_users_on_role"
  end

  add_foreign_key "ai_messages", "portfolios"
  add_foreign_key "ai_messages", "users"
  add_foreign_key "ai_reports", "portfolios"
  add_foreign_key "holdings", "portfolios"
  add_foreign_key "portfolios", "users"
  add_foreign_key "users", "organizations"
end
