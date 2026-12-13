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

ActiveRecord::Schema[8.1].define(version: 2026_12_13_211707) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "book_copies", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.datetime "deleted"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_book_copies_on_book_id"
  end

  create_table "books", force: :cascade do |t|
    t.bigint "library_id", null: false
    t.string "bid", limit: 255, null: false, collation: "C"
    t.text "title", null: false
    t.text "author", null: false
    t.integer "quantity", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["library_id", "bid"], name: "index_books_on_library_id_and_bid", unique: true
    t.check_constraint "quantity >= 0", name: "books_quantity_nonnegative"
  end

  create_table "libraries", force: :cascade do |t|
    t.text "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "readers", force: :cascade do |t|
    t.bigint "library_id", null: false
    t.integer "card_number", null: false
    t.string "full_name", null: false
    t.string "email", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_number"], name: "index_readers_on_card_number", unique: true
    t.index ["library_id", "email"], name: "index_readers_on_library_id_and_email", unique: true
    t.check_constraint "card_number >= 100000 AND card_number <= 999999", name: "readers_card_number_six_digits"
  end

  add_foreign_key "book_copies", "books", on_delete: :restrict
  add_foreign_key "books", "libraries", on_delete: :restrict
  add_foreign_key "readers", "libraries", on_delete: :restrict
end
