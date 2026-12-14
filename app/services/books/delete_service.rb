# frozen_string_literal: true

module Books
  # Retires a book while preserving its identity and borrowing history.
  class DeleteService
    def self.call(...) = new(...).call

    def initialize(library:, book_id:)
      @library = library
      @book_id = book_id
    end

    def call
      book = @library.books.find(@book_id)
      book.with_lock do
        book.update!(deleted: Time.current) unless book.deleted?
      end

      Result.new(success: true, data: nil, errors: [], code: :deleted)
    end
  end
end
