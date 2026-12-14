# frozen_string_literal: true

# Stores library memberships with unique cards and library-scoped emails.
class CreateReaders < ActiveRecord::Migration[8.1]
  def change
    create_table :readers do |table|
      table.references :library, null: false, index: false, foreign_key: { on_delete: :restrict }
      table.integer :card_number, null: false
      table.string :full_name, null: false
      table.string :email, null: false
      table.timestamps
      table.check_constraint 'card_number BETWEEN 100000 AND 999999', name: 'readers_card_number_six_digits'
    end

    add_index :readers, :card_number, unique: true
    add_index :readers, %i[library_id email], unique: true
  end
end
