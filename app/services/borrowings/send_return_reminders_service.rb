# frozen_string_literal: true

module Borrowings
  # Logs each reminder once, including when daily jobs overlap or are retried.
  class SendReturnRemindersService
    def self.call = new.call

    def call
      today = Date.current
      Borrowing.where(returned_at: nil, due_on: [today, today + 3]).find_each do |borrowing|
        borrowing.with_lock { log_reminder(borrowing, today) }
      end

      Result.new(success: true, data: nil, errors: [], code: :ok)
    end

    private

    def log_reminder(borrowing, today)
      return if borrowing.returned_at?

      days_left = (borrowing.due_on - today).to_i
      return unless [0, 3].include?(days_left)

      sent_at = days_left.zero? ? :due_reminder_sent_at : :reminder_sent_at
      return if borrowing.public_send(sent_at)

      Rails.logger.info(email_payload(borrowing, days_left).to_json)
      borrowing.update!(sent_at => Time.current)
    end

    def email_payload(borrowing, days_left)
      {
        event: "book_return_reminder", borrowing_id: borrowing.id,
        to: borrowing.reader.email,
        subject: "Library reminder: book due #{days_left.zero? ? "today" : "in 3 days"}",
        body: "Please return #{borrowing.book.title} to #{borrowing.book.library.name} by #{borrowing.due_on.iso8601}."
      }
    end
  end
end
