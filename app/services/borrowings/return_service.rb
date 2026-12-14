# frozen_string_literal: true

module Borrowings
  class ReturnService
    def self.call(...) = new(...).call

    def initialize(library:, book_id:, returned_at: nil)
      @library = library
      @book_id = book_id
      @returned_at = returned_at
    end

    def call
      book = @library.books.find(@book_id)

      book.with_lock do
        borrowing = book.borrowings.find_by(returned_at: nil) || book.borrowings.order(id: :desc).first!

        return success(borrowing) if borrowing.returned_at?

        timestamp = return_timestamp
        unless timestamp
          return failure([{ field: 'returned_at', code: 'invalid', message: 'must be an ISO 8601 timestamp' }])
        end

        return success(borrowing) if borrowing.update(returned_at: timestamp)

        failure(borrowing.errors.map do |error|
          { field: error.attribute.to_s, code: error.type.to_s, message: error.message }
        end)
      end
    end

    private

    def return_timestamp
      return Time.current if @returned_at.nil?
      return unless @returned_at.is_a?(String)

      DateTime.iso8601(@returned_at).to_time
    rescue Date::Error
      nil
    end

    def success(borrowing)
      Result.new(success: true, data: borrowing, errors: [], code: :ok)
    end

    def failure(errors)
      Result.new(success: false, data: nil, errors: errors, code: :unprocessable_content)
    end
  end
end
