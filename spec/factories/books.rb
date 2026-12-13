# frozen_string_literal: true

FactoryBot.define do
  factory :book do
    library
    sequence(:bid) { |number| "BOOK-#{number}" }
    title { 'Dune' }
    author { 'Frank Herbert' }
    quantity { 0 }
  end
end
