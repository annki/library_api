# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Borrow and return books', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:book) { create(:book) }
  let(:reader) { create(:reader, library: book.library) }
  let(:book_path) { "/api/v1/libraries/#{book.library_id}/books/#{book.id}" }
  let(:path) { "#{book_path}/borrowings" }
  let(:return_path) { "#{book_path}/return" }
  let(:borrow_path) { "#{book_path}/borrow" }
  let(:attributes) { { reader_id: reader.id } }

  def borrow(attributes = self.attributes)
    post borrow_path, params: attributes, as: :json
  end

  it 'records a checkout with server time and returns its details' do
    freeze_time do
      expect { borrow(attributes.merge(borrowed_at: 1.year.ago, returned_at: Time.current)) }
        .to change(Borrowing, :count).by(1)

      expect(response).to have_http_status(:created)
      borrowing = Borrowing.last.reload
      expect(borrowing).to have_attributes(book: book, reader: reader, borrowed_at: Time.current,
                                           due_on: Time.current.to_date + 30, returned_at: nil)
      expect(response.parsed_body.fetch('data')).to include(
        'id' => borrowing.id, 'book_id' => book.id, 'reader_id' => reader.id,
        'borrowed_at' => Time.current.iso8601(3), 'due_on' => (Time.current.to_date + 30).iso8601, 'returned_at' => nil
      )
    end
  end

  it 'does not expose checkout at the old borrowings route' do
    expect { post path, params: attributes, as: :json }.not_to change(Borrowing, :count)

    expect(response).to have_http_status(:not_found)
  end

  it 'rejects a second active loan without changing history' do
    existing = create(:borrowing, book: book, reader: reader)

    expect { borrow }.not_to change(Borrowing, :count)

    expect(response).to have_http_status(:conflict)
    expect(existing.reload.returned_at).to be_nil
  end

  it 'rejects a retired book' do
    book.update!(deleted: Time.current)

    expect { borrow }.not_to change(Borrowing, :count)

    expect(response).to have_http_status(:not_found)
  end

  it 'rejects a reader from another library' do
    expect { borrow(attributes.merge(reader_id: create(:reader).id)) }.not_to change(Borrowing, :count)

    expect(response).to have_http_status(:not_found)
  end

  it 'rejects an unknown reader' do
    borrow(attributes.merge(reader_id: -1))

    expect(response).to have_http_status(:not_found)
  end

  it 'rejects a book from another library' do
    post "/api/v1/libraries/#{create(:library).id}/books/#{book.id}/borrow",
         params: attributes, as: :json

    expect(response).to have_http_status(:not_found)
    expect(Borrowing.count).to eq(0)
  end

  it 'rejects an unknown library' do
    post "/api/v1/libraries/-1/books/#{book.id}/borrow", params: attributes, as: :json

    expect(response).to have_http_status(:not_found)
  end

  [{}, { reader_id: [] }, { reader_id: {} }].each do |invalid|
    it "rejects invalid reader input: #{invalid.inspect}" do
      borrow(attributes.except(:reader_id).merge(invalid))

      expect(response).to have_http_status(:unprocessable_content)
      expect(Borrowing.count).to eq(0)
    end
  end

  it 'sets a 30-day deadline even when a client supplies a different due date' do
    freeze_time do
      borrow(attributes.merge(due_on: 'invalid'))

      expect(response).to have_http_status(:created)
      expect(Borrowing.last.reload.due_on).to eq(Time.current.to_date + 30)
    end
  end

  it 'preserves completed history when the book is borrowed again' do
    borrow
    first = Borrowing.last
    patch return_path, as: :json

    expect(response).to have_http_status(:ok)
    expect(first.reload.returned_at).to be_present
    expect(response.parsed_body.fetch('data')).to include('id' => first.id, 'reader_id' => reader.id)
    expect(response.parsed_body.fetch('data').fetch('returned_at')).to be_present

    expect { borrow }.to change(Borrowing, :count).by(1)
    expect(response).to have_http_status(:created)
    expect(first.reload.returned_at).to be_present
    expect(Borrowing.last.returned_at).to be_nil
  end

  it 'records the current timestamp when returning without a body' do
    freeze_time do
      borrowing = create(:borrowing, book: book, reader: reader)
      patch return_path, as: :json

      expect(response).to have_http_status(:ok)
      expect(borrowing.reload.returned_at).to eq(Time.current)
    end
  end

  it 'accepts a supplied return timestamp' do
    borrowing = create(:borrowing, book: book, reader: reader, borrowed_at: 3.days.ago)
    timestamp = 1.day.ago.change(usec: 0)

    patch return_path, params: { returned_at: timestamp.iso8601 }, as: :json

    expect(response).to have_http_status(:ok)
    expect(borrowing.reload.returned_at).to eq(timestamp)
  end

  it 'preserves an existing return timestamp when the return is retried' do
    borrowing = create(:borrowing, book: book, reader: reader, borrowed_at: 2.days.ago, returned_at: 1.day.ago)
    timestamp = borrowing.returned_at

    patch return_path, as: :json

    expect(response).to have_http_status(:ok)
    expect(borrowing.reload.returned_at).to eq(timestamp)
  end

  ['invalid', '', [], {}, 123, false, '2026-02-30T12:00:00Z'].each do |timestamp|
    it "rejects an invalid return timestamp: #{timestamp.inspect}" do
      borrowing = create(:borrowing, book: book, reader: reader)

      patch return_path, params: { returned_at: timestamp }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(borrowing.reload.returned_at).to be_nil
    end
  end

  it 'rejects a return timestamp before checkout' do
    borrowing = create(:borrowing, book: book, reader: reader)

    patch return_path, params: { returned_at: 1.day.ago.iso8601 }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(borrowing.reload.returned_at).to be_nil
  end

  it 'does not expose the old return route' do
    borrowing = create(:borrowing, book: book, reader: reader)

    patch "#{path}/#{borrowing.id}/return", as: :json

    expect(response).to have_http_status(:not_found)
    expect(borrowing.reload.returned_at).to be_nil
  end

  it 'allows returning a loan for a retired book' do
    borrowing = create(:borrowing, book: book, reader: reader)
    book.update!(deleted: Time.current)

    patch return_path, as: :json

    expect(response).to have_http_status(:ok)
    expect(borrowing.reload.returned_at).to be_present
  end

  it 'returns the active loan and preserves earlier history' do
    previous = create(:borrowing, book: book, reader: reader, borrowed_at: 2.days.ago, returned_at: 1.day.ago)
    current = create(:borrowing, book: book, reader: reader)
    returned_at = previous.returned_at

    patch return_path, as: :json

    expect(response).to have_http_status(:ok)
    expect(previous.reload.returned_at).to eq(returned_at)
    expect(current.reload.returned_at).to be_present
    expect(Borrowing.count).to eq(2)
  end

  it 'does not return a loan belonging to a different book' do
    borrowing = create(:borrowing)

    patch return_path, as: :json

    expect(response).to have_http_status(:not_found)
    expect(borrowing.reload.returned_at).to be_nil
  end

  it 'does not return a loan through a different library' do
    borrowing = create(:borrowing, book: book, reader: reader)

    patch "/api/v1/libraries/#{create(:library).id}/books/#{book.id}/return", as: :json

    expect(response).to have_http_status(:not_found)
    expect(borrowing.reload.returned_at).to be_nil
  end

  it 'returns not found when the book has never been borrowed' do
    patch return_path, as: :json

    expect(response).to have_http_status(:not_found)
  end
end
