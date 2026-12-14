# frozen_string_literal: true

FactoryBot.define do
  factory :library do
    sequence(:name) { |number| "Library #{number}" }
  end
end
