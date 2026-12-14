# frozen_string_literal: true

module Books
  class CreateService
    TEXT_FIELDS = %i[bid title author].freeze

    def self.call(...) = new(...).call

    def initialize(library:, attributes:)
      @library = library
      @attributes = attributes.symbolize_keys
    end

    def call
      errors = input_errors
      book = build_book

      return failure(validation_errors(book, errors)) if errors.any?
      return failure(model_errors(book)) unless book.save

      Result.new(success: true, data: creation_snapshot(book), errors: [], code: :created)
    end

    private

    def build_book
      text = @attributes.slice(*TEXT_FIELDS).select { |_field, value| value.is_a?(String) || value.nil? }
      @library.books.build(text)
    end

    def validation_errors(book, input_errors)
      book.valid?
      invalid_fields = input_errors.map { |error| error[:field] }

      input_errors + model_errors(book).reject { |error| invalid_fields.include?(error[:field]) }
    end

    def creation_snapshot(book)
      {
        id: book.id, library_id: book.library_id, bid: book.bid, title: book.title,
        author: book.author
      }.freeze
    end

    def input_errors
      TEXT_FIELDS.filter_map do |field|
        value = @attributes[field]
        field_error(field, 'invalid_type', 'must be text') unless value.nil? || value.is_a?(String)
      end
    end

    def model_errors(book)
      book.errors.map do |error|
        field_error(error.attribute, error.type.to_s, error.message)
      end
    end

    def field_error(field, code, message)
      { field: field.to_s, code: code, message: message }
    end

    def failure(errors)
      Result.new(success: false, data: nil, errors: errors.freeze, code: :validation_failed)
    end
  end
end
