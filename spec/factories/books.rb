# frozen_string_literal: true

FactoryBot.define do
  factory :book do
    library
    sequence(:bid, 100_000, &:to_s)
    title { 'Dune' }
    author { 'Frank Herbert' }
  end
end
