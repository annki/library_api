# frozen_string_literal: true

module Books
  class ListService
    def self.call(...) = new(...).call

    def initialize(library:)
      @library = library
    end

    def call
      data = @library.books.active.order(:id).pluck(
        :id, :library_id, :bid, :title, :author, availability_expression
      ).map do |id, library_id, bid, title, author, is_available|
        { id: id, library_id: library_id, bid: bid, title: title, author: author,
          available: is_available }.transform_values(&:freeze).freeze
      end.freeze

      Result.new(success: true, data: data, errors: [], code: :listed)
    end

    private

    def availability_expression
      Borrowing.where(returned_at: nil)
               .where('borrowings.book_id = books.id')
               .arel.exists.not
    end
  end
end
