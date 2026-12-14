# frozen_string_literal: true

module Books
  # Retrieves a library's book with its complete borrowing and reader history.
  class ShowService
    def self.call(...) = new(...).call

    def initialize(library:, book_id:)
      @library = library
      @book_id = book_id
    end

    def call
      book = @library.books.find(@book_id)
      history = book.borrowings.order(borrowed_at: :desc, id: :desc).preload(:reader)

      data = book.as_json(only: %i[id library_id bid title author]).merge(
        'borrowings' => history.as_json(
          only: %i[id book_id reader_id borrowed_at due_on returned_at],
          include: { reader: { only: %i[id card_number full_name email] } }
        )
      )

      Result.new(success: true, data: data, errors: [], code: :ok)
    end
  end
end
