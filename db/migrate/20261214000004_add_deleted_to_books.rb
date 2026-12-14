# frozen_string_literal: true

# Keeps deleted books available to historical associations.
class AddDeletedToBooks < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :deleted, :datetime
  end
end
