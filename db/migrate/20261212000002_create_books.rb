# frozen_string_literal: true

class CreateBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |table|
      table.references :library, null: false, index: false, foreign_key: { on_delete: :restrict }
      table.string :bid, limit: 255, null: false, collation: 'C'
      table.text :title, null: false
      table.text :author, null: false
      table.timestamps
    end
    add_index :books, %i[library_id bid], unique: true
  end
end
