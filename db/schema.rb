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

ActiveRecord::Schema[8.0].define(version: 2026_06_08_090005) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "accounts", force: :cascade do |t|
    t.string "name", null: false
    t.string "code", null: false
    t.integer "account_type", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "party_id"
    t.index ["code"], name: "index_accounts_on_code", unique: true
    t.index ["party_id"], name: "index_accounts_on_party_id"
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "articles", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_articles_on_name", unique: true
  end

  create_table "audit_logs", force: :cascade do |t|
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.bigint "user_id"
    t.string "action", null: false
    t.jsonb "before_state", default: {}, null: false
    t.jsonb "after_state", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["subject_type", "subject_id"], name: "index_audit_logs_on_subject"
    t.index ["user_id"], name: "index_audit_logs_on_user_id"
  end

  create_table "colors", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_colors_on_name", unique: true
  end

  create_table "consumables", force: :cascade do |t|
    t.integer "kind", null: false
    t.integer "on_hand_qty", default: 0, null: false
    t.decimal "avg_cost", precision: 12, scale: 2, default: "0.0", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["kind"], name: "index_consumables_on_kind", unique: true
  end

  create_table "designs", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_designs_on_name", unique: true
  end

  create_table "journal_entries", force: :cascade do |t|
    t.date "entry_date", null: false
    t.string "memo"
    t.string "source_type"
    t.bigint "source_id"
    t.integer "status", default: 0, null: false
    t.bigint "reversed_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["reversed_by_id"], name: "index_journal_entries_on_reversed_by_id"
    t.index ["source_type", "source_id"], name: "index_journal_entries_on_source"
  end

  create_table "journal_lines", force: :cascade do |t|
    t.bigint "journal_entry_id", null: false
    t.bigint "account_id", null: false
    t.bigint "party_id"
    t.decimal "debit", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "credit", precision: 14, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_journal_lines_on_account_id"
    t.index ["journal_entry_id"], name: "index_journal_lines_on_journal_entry_id"
    t.index ["party_id"], name: "index_journal_lines_on_party_id"
  end

  create_table "parties", force: :cascade do |t|
    t.string "name", null: false
    t.integer "party_type", null: false
    t.integer "customer_kind"
    t.string "phone"
    t.text "address"
    t.decimal "opening_balance", precision: 12, scale: 2, default: "0.0", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "product_variants", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.bigint "design_id", null: false
    t.bigint "size_id", null: false
    t.bigint "color_id"
    t.integer "source_type", default: 0, null: false
    t.string "label"
    t.string "internal_code"
    t.decimal "sale_price", precision: 12, scale: 2
    t.decimal "avg_cost", precision: 12, scale: 2, default: "0.0", null: false
    t.integer "on_hand_qty", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "design_id", "color_id", "size_id"], name: "idx_product_variants_unique_with_color", unique: true, where: "(color_id IS NOT NULL)"
    t.index ["article_id", "design_id", "size_id"], name: "idx_product_variants_unique_no_color", unique: true, where: "(color_id IS NULL)"
    t.index ["article_id"], name: "index_product_variants_on_article_id"
    t.index ["color_id"], name: "index_product_variants_on_color_id"
    t.index ["design_id"], name: "index_product_variants_on_design_id"
    t.index ["internal_code"], name: "index_product_variants_on_internal_code", unique: true
    t.index ["size_id"], name: "index_product_variants_on_size_id"
  end

  create_table "purchase_lines", force: :cascade do |t|
    t.bigint "purchase_id", null: false
    t.string "stockable_type", null: false
    t.bigint "stockable_id", null: false
    t.decimal "quantity", precision: 14, scale: 2, null: false
    t.decimal "unit_cost", precision: 12, scale: 2, null: false
    t.decimal "line_total", precision: 14, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["purchase_id"], name: "index_purchase_lines_on_purchase_id"
    t.index ["stockable_type", "stockable_id"], name: "index_purchase_lines_on_stockable"
  end

  create_table "purchases", force: :cascade do |t|
    t.bigint "supplier_id", null: false
    t.date "purchase_date", null: false
    t.integer "purchase_type", null: false
    t.integer "status", default: 0, null: false
    t.integer "finished_source"
    t.decimal "paid_cash", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "paid_bank", precision: 12, scale: 2, default: "0.0", null: false
    t.string "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["supplier_id"], name: "index_purchases_on_supplier_id"
  end

  create_table "raw_materials", force: :cascade do |t|
    t.string "name", null: false
    t.integer "unit", null: false
    t.decimal "on_hand_qty", precision: 14, scale: 2, default: "0.0", null: false
    t.decimal "avg_cost", precision: 12, scale: 2, default: "0.0", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_raw_materials_on_name", unique: true
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "size_set_memberships", force: :cascade do |t|
    t.bigint "size_set_id", null: false
    t.bigint "size_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["size_id"], name: "index_size_set_memberships_on_size_id"
    t.index ["size_set_id", "size_id"], name: "index_size_set_memberships_on_size_set_id_and_size_id", unique: true
    t.index ["size_set_id"], name: "index_size_set_memberships_on_size_set_id"
  end

  create_table "size_sets", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_size_sets_on_name", unique: true
  end

  create_table "sizes", force: :cascade do |t|
    t.integer "number", null: false
    t.string "age_range"
    t.decimal "length", precision: 5, scale: 2
    t.decimal "chest", precision: 5, scale: 2
    t.decimal "sleeve", precision: 5, scale: 2
    t.decimal "neck", precision: 5, scale: 2
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["number"], name: "index_sizes_on_number", unique: true
  end

  create_table "stock_movements", force: :cascade do |t|
    t.string "stockable_type", null: false
    t.bigint "stockable_id", null: false
    t.integer "stage", null: false
    t.decimal "quantity", precision: 14, scale: 2, null: false
    t.decimal "unit_cost", precision: 12, scale: 2, default: "0.0", null: false
    t.string "source_type"
    t.bigint "source_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "reversed", default: false, null: false
    t.index ["reversed"], name: "index_stock_movements_on_reversed"
    t.index ["source_type", "source_id"], name: "index_stock_movements_on_source"
    t.index ["stockable_type", "stockable_id"], name: "index_stock_movements_on_stockable"
  end

  create_table "users", force: :cascade do |t|
    t.string "username", null: false
    t.string "password_digest", null: false
    t.integer "role", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "accounts", "parties"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "audit_logs", "users"
  add_foreign_key "journal_entries", "journal_entries", column: "reversed_by_id"
  add_foreign_key "journal_lines", "accounts"
  add_foreign_key "journal_lines", "journal_entries"
  add_foreign_key "journal_lines", "parties"
  add_foreign_key "product_variants", "articles"
  add_foreign_key "product_variants", "colors"
  add_foreign_key "product_variants", "designs"
  add_foreign_key "product_variants", "sizes"
  add_foreign_key "purchase_lines", "purchases"
  add_foreign_key "purchases", "parties", column: "supplier_id"
  add_foreign_key "sessions", "users"
  add_foreign_key "size_set_memberships", "size_sets"
  add_foreign_key "size_set_memberships", "sizes"
end
