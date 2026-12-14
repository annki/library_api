# frozen_string_literal: true

# Persists reminder delivery state for safe reruns.
class AddReminderTimestampsToBorrowings < ActiveRecord::Migration[8.1]
  def change
    change_table :borrowings, bulk: true do |t|
      t.datetime :reminder_sent_at
      t.datetime :due_reminder_sent_at
    end
    add_index :borrowings, :due_on, where: "returned_at IS NULL", name: "index_borrowings_on_active_due_on"
  end
end
