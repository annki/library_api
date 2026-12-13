# frozen_string_literal: true

class CreateBookCopies < ActiveRecord::Migration[8.1]
  def change
    create_table :book_copies do |table|
      table.references :book, null: false, foreign_key: { on_delete: :restrict }
      table.datetime :deleted, precision: 6
      table.timestamps
    end
  end
end
