# frozen_string_literal: true

# Stores borrowing history and permits only one active loan per book.
class CreateBorrowings < ActiveRecord::Migration[8.1]
  def change # rubocop:disable Metrics/MethodLength
    create_table :borrowings do |table|
      table.references :book, null: false, foreign_key: { on_delete: :restrict }
      table.references :reader, null: false, foreign_key: { on_delete: :restrict }
      table.datetime :borrowed_at, null: false
      table.date :due_on, null: false
      table.datetime :returned_at
      table.timestamps

      table.check_constraint 'due_on >= borrowed_at::date', name: 'borrowings_due_on_after_checkout'
      table.check_constraint 'returned_at >= borrowed_at', name: 'borrowings_returned_at_after_checkout'
    end

    add_index :borrowings, :book_id, unique: true, where: 'returned_at IS NULL',
                                     name: 'index_borrowings_on_active_book'
  end
end
