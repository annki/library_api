# frozen_string_literal: true

FactoryBot.define do
  factory :reader do
    library
    sequence(:card_number, 100_000)
    full_name { 'Anna Kowalska' }
    sequence(:email) { |number| "reader-#{number}@example.com" }
  end
end
