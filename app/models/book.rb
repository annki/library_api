# frozen_string_literal: true

class Book < ApplicationRecord
  belongs_to :library

  has_many :borrowings, dependent: :restrict_with_error
  has_many :readers, through: :borrowings

  scope :active, -> { where(deleted: nil) }

  normalizes :bid, :title, :author, with: ->(value) { value.gsub(/\A[[:space:]]+|[[:space:]]+\z/u, '') }

  validates :bid, :title, :author, presence: true
  validates :bid, format: { with: /\A[1-9][0-9]{5}\z/, message: 'must be a six-digit number without leading zeroes' },
                  allow_blank: true
  validates :bid, uniqueness: { scope: :library_id, case_sensitive: true }
end
