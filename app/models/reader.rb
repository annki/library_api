# frozen_string_literal: true

# A library membership identified by a globally unique library card.
class Reader < ApplicationRecord
  WHITESPACE = "\u0009-\u000D\u0020\u0085\u00A0\u1680\u2000-\u200A\u2028\u2029\u202F\u205F\u3000"
  BOUNDARY_WHITESPACE = /\A[#{WHITESPACE}]+|[#{WHITESPACE}]+\z/u
  EMAIL_FORMAT = /\A[^@#{WHITESPACE}]+@[^@#{WHITESPACE}]+\z/u

  belongs_to :library

  has_many :borrowings, dependent: :restrict_with_error
  has_many :books, through: :borrowings

  normalizes :full_name, with: ->(value) { value.gsub(BOUNDARY_WHITESPACE, '') }
  normalizes :email, with: ->(value) { value.gsub(BOUNDARY_WHITESPACE, '').downcase }

  validates :card_number, :full_name, :email, presence: true
  validates :email, format: { with: EMAIL_FORMAT }, uniqueness: { scope: :library_id }
  validates :card_number, uniqueness: true
  validate :six_digit_card_number

  private

  def six_digit_card_number
    value = card_number_before_type_cast
    return if (value.is_a?(Integer) || value.is_a?(String)) && /\A[1-9][0-9]{5}\z/.match?(value.to_s)

    errors.add(:card_number, :invalid)
  end
end
