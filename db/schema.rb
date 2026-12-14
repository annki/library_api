# frozen_string_literal: true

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

ActiveRecord::Schema[8.1].define(version: 20_261_214_000_005) do
  # These are extensions that must be enabled in order to support this database
  enable_extension 'pg_catalog.plpgsql'

  create_table 'books', force: :cascade do |t|
    t.bigint 'library_id', null: false
    t.string 'bid', limit: 255, null: false, collation: 'C'
    t.text 'title', null: false
    t.text 'author', null: false
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
    t.datetime 'deleted'
    t.index %w[library_id bid], name: 'index_books_on_library_id_and_bid', unique: true
  end

  create_table 'borrowings', force: :cascade do |t|
    t.bigint 'book_id', null: false
    t.bigint 'reader_id', null: false
    t.datetime 'borrowed_at', null: false
    t.date 'due_on', null: false
    t.datetime 'returned_at'
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
    t.datetime 'reminder_sent_at'
    t.datetime 'due_reminder_sent_at'
    t.index ['book_id'], name: 'index_borrowings_on_active_book', unique: true, where: '(returned_at IS NULL)'
    t.index ['book_id'], name: 'index_borrowings_on_book_id'
    t.index ['due_on'], name: 'index_borrowings_on_active_due_on', where: '(returned_at IS NULL)'
    t.index ['reader_id'], name: 'index_borrowings_on_reader_id'
    t.check_constraint 'due_on >= borrowed_at::date', name: 'borrowings_due_on_after_checkout'
    t.check_constraint 'returned_at >= borrowed_at', name: 'borrowings_returned_at_after_checkout'
  end

  create_table 'libraries', force: :cascade do |t|
    t.text 'name', null: false
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
  end

  create_table 'readers', force: :cascade do |t|
    t.bigint 'library_id', null: false
    t.integer 'card_number', null: false
    t.string 'full_name', null: false
    t.string 'email', null: false
    t.datetime 'created_at', null: false
    t.datetime 'updated_at', null: false
    t.index ['card_number'], name: 'index_readers_on_card_number', unique: true
    t.index %w[library_id email], name: 'index_readers_on_library_id_and_email', unique: true
    t.check_constraint 'card_number >= 100000 AND card_number <= 999999', name: 'readers_card_number_six_digits'
  end

  add_foreign_key 'books', 'libraries', on_delete: :restrict
  add_foreign_key 'borrowings', 'books', on_delete: :restrict
  add_foreign_key 'borrowings', 'readers', on_delete: :restrict
  add_foreign_key 'readers', 'libraries', on_delete: :restrict
end
