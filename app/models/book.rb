# frozen_string_literal: true

class Book < ApplicationRecord
  belongs_to :library
  has_many :book_copies, dependent: :restrict_with_error

  normalizes :bid, :title, :author, with: ->(value) { value.gsub(/\A[[:space:]]+|[[:space:]]+\z/u, '') }

  validates :bid, :title, :author, presence: true
  validates :bid, length: { maximum: 255 }, uniqueness: { scope: :library_id, case_sensitive: true }
  validates :quantity,
            numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 2_147_483_647 }
end
