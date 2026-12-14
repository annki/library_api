# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Book details', type: :request do
  it 'returns book details and the full history ordered by borrow date, newest first' do
    book = create(:book)
    recent = create(:borrowing, book: book, borrowed_at: 2.days.ago, returned_at: 1.day.ago)
    oldest = create(:borrowing, book: book, borrowed_at: 10.days.ago, returned_at: 9.days.ago)
    current = create(:borrowing, book: book)
    create(:borrowing, book: create(:book, library: book.library))

    get "/api/v1/libraries/#{book.library_id}/books/#{book.id}", params: { limit: 1 }

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('data')).to eq(
      'id' => book.id, 'library_id' => book.library_id, 'bid' => book.bid,
      'title' => book.title, 'author' => book.author,
      'borrowings' => [current, recent, oldest].map do |borrowing|
        borrowing.as_json(only: %i[id book_id reader_id borrowed_at due_on returned_at]).merge(
          'reader' => borrowing.reader.as_json(only: %i[id card_number full_name email])
        )
      end
    )
  end

  it 'orders equal borrow dates by descending borrowing ID' do
    book = create(:book)
    borrowed_at = 3.days.ago
    first = create(:borrowing, book: book, borrowed_at: borrowed_at, returned_at: 2.days.ago)
    second = create(:borrowing, book: book, borrowed_at: borrowed_at, returned_at: 1.day.ago)

    get "/api/v1/libraries/#{book.library_id}/books/#{book.id}"

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('data', 'borrowings').pluck('id')).to eq([second.id, first.id])
  end

  it 'returns an empty history for a book that has never been borrowed' do
    book = create(:book)

    get "/api/v1/libraries/#{book.library_id}/books/#{book.id}"

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('data', 'borrowings')).to eq([])
  end

  it 'keeps the history of a retired book accessible' do
    borrowing = create(:borrowing)
    book = borrowing.book
    book.update!(deleted: Time.current)

    get "/api/v1/libraries/#{book.library_id}/books/#{book.id}"

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('data', 'borrowings').pluck('id')).to eq([borrowing.id])
  end

  it 'returns not found for a book in another library' do
    book = create(:book)
    library = create(:library)

    get "/api/v1/libraries/#{library.id}/books/#{book.id}"

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body.fetch('errors')).to include(
      a_hash_including('field' => 'book_id', 'code' => 'not_found')
    )
  end

  it 'returns not found for an unknown book' do
    get "/api/v1/libraries/#{create(:library).id}/books/-1"

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body.fetch('errors')).to include(
      a_hash_including('field' => 'book_id', 'code' => 'not_found')
    )
  end

  it 'returns not found for an unknown library' do
    get '/api/v1/libraries/-1/books/1'

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body.fetch('errors')).to include(
      a_hash_including('field' => 'library_id', 'code' => 'not_found')
    )
  end
end
