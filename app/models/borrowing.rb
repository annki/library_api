# frozen_string_literal: true

# Records a book checkout and preserves its history after return.
class Borrowing < ApplicationRecord
  belongs_to :book
  belongs_to :reader

  validates :borrowed_at, :due_on, presence: true
  validates :book_id, uniqueness: { conditions: -> { where(returned_at: nil) } }, if: -> { returned_at.nil? }
  validate :reader_belongs_to_book_library
  validate :dates_are_in_order

  private

  def reader_belongs_to_book_library
    return unless book && reader
    return if book.library == reader.library

    errors.add(:reader, 'must belong to the same library as the book')
  end

  def dates_are_in_order
    return unless borrowed_at

    errors.add(:due_on, 'must be on or after checkout') if due_on && due_on < borrowed_at.to_date
    errors.add(:returned_at, 'must be on or after checkout') if returned_at && returned_at < borrowed_at
  end
end
