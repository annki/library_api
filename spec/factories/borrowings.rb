# frozen_string_literal: true

FactoryBot.define do
  factory :borrowing do
    book
    reader { association(:reader, library: book.library) }
    borrowed_at { Time.current }
    due_on { borrowed_at.to_date + 30 }
    returned_at { nil }
  end
end
