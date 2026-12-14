# frozen_string_literal: true

module Borrowings
  class CreateService
    BORROW_DAYS = 30

    def self.call(...) = new(...).call

    def initialize(library:, book_id:, reader_id:)
      @library = library
      @book_id = book_id
      @reader_id = reader_id
    end

    def call
      book = @library.books.find(@book_id)
      book.with_lock do
        raise ActiveRecord::RecordNotFound.new(nil, 'Book') if book.deleted?

        unless valid_reader_id?
          return failure([{ field: 'reader_id', code: 'invalid', message: 'must be an integer' }],
                         :unprocessable_content)
        end

        reader = @library.readers.find(@reader_id)
        if book.borrowings.exists?(returned_at: nil)
          return failure([{ field: 'book_id', code: 'already_borrowed', message: 'Book is already borrowed' }],
                         :conflict)
        end

        borrowed_at = Time.current
        borrowing = book.borrowings.create!(reader: reader, borrowed_at: borrowed_at,
                                            due_on: borrowed_at.to_date + BORROW_DAYS)

        Result.new(success: true, data: borrowing, errors: [], code: :created)
      end
    end

    private

    def valid_reader_id?
      (@reader_id.is_a?(Integer) || @reader_id.is_a?(String)) && /\A-?[0-9]+\z/.match?(@reader_id.to_s)
    end

    def failure(errors, code)
      Result.new(success: false, data: nil, errors: errors, code: code)
    end
  end
end
