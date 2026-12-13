# frozen_string_literal: true

class CreateLibraries < ActiveRecord::Migration[8.1]
  def change
    create_table :libraries do |table|
      table.text :name, null: false
      table.timestamps
    end
  end
end
