# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Books API', type: :request do
  it 'creates a book with only identity and catalog fields' do
    library = create(:library)
    post "/api/v1/libraries/#{library.id}/books",
         params: { book: { bid: '100001', title: 'Dune', author: 'Frank Herbert' } }, as: :json
    expect(response).to have_http_status(:created)
    book = library.books.find_by!(bid: '100001')
    expect(response.parsed_body.fetch('data')).to eq('id' => book.id, 'library_id' => library.id,
                                                     'bid' => '100001', 'title' => 'Dune', 'author' => 'Frank Herbert')
  end

  %w[000000 000123 012345 12345 1234567 ABC123].each do |bid|
    it "rejects invalid BID #{bid} through the API" do
      library = create(:library)
      post "/api/v1/libraries/#{library.id}/books",
           params: { book: { bid: bid, title: 'Dune', author: 'Frank Herbert' } }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.fetch('errors')).to include(
        a_hash_including('field' => 'bid', 'code' => 'invalid',
                         'message' => 'must be a six-digit number without leading zeroes')
      )
      expect(library.books.count).to eq(0)
    end
  end

  it 'creates separate books with the same title and author and different BIDs' do
    library = create(:library)
    %w[100001 100002].each do |bid|
      post "/api/v1/libraries/#{library.id}/books",
           params: { book: { bid: bid, title: 'Dune', author: 'Herbert' } }, as: :json
      expect(response).to have_http_status(:created)
    end
    expect(library.books.pluck(:bid)).to match_array(%w[100001 100002])
  end

  it 'rejects duplicate BIDs within a library' do
    existing = create(:book, bid: '100001')
    post "/api/v1/libraries/#{existing.library_id}/books",
         params: { book: { bid: '100001', title: 'Other', author: 'Other' } }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body.fetch('errors')).to include(a_hash_including('field' => 'bid', 'code' => 'taken'))
    expect(Book.count).to eq(1)
    expect(existing.reload.title).to eq('Dune')
  end

  it 'allows the same BID in different libraries' do
    existing = create(:book, bid: '100001')
    library = create(:library)
    post "/api/v1/libraries/#{library.id}/books",
         params: { book: { bid: '100001', title: 'Other', author: 'Other' } }, as: :json
    expect(response).to have_http_status(:created)
    expect(library.books.find_by!(bid: existing.bid).title).to eq('Other')
    expect(existing.reload.title).to eq('Dune')
  end

  it 'lists only books belonging to the requested library with their availability' do
    book = create(:book)
    create(:book)
    get "/api/v1/libraries/#{book.library_id}/books"
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('data')).to eq([
                                                       { 'id' => book.id, 'library_id' => book.library_id, 'bid' => book.bid,
                                                         'title' => book.title, 'author' => book.author,
                                                         'available' => true }
                                                     ])
  end

  it 'uses outstanding borrowings to determine availability without duplicating books with history' do
    library = create(:library)
    available = create(:book, library: library)
    returned = create(:book, library: library)
    borrowed = create(:book, library: library)
    overdue = create(:book, library: library)
    [returned, borrowed].each do |book|
      2.times do
        create(:borrowing, book: book, borrowed_at: 3.days.ago, returned_at: 2.days.ago)
      end
    end
    create(:borrowing, book: borrowed)
    create(:borrowing, book: overdue, borrowed_at: 40.days.ago, due_on: 10.days.ago.to_date)
    create(:borrowing)

    get "/api/v1/libraries/#{library.id}/books"

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('data').map { |book| book.values_at('id', 'available') }).to eq(
      [[available.id, true], [returned.id, true], [borrowed.id, false], [overdue.id, false]]
    )
  end

  it 'makes a book available in the listing after its outstanding borrowing is returned' do
    borrowing = create(:borrowing)
    book = borrowing.book
    path = "/api/v1/libraries/#{book.library_id}/books"

    get path
    expect(response.parsed_body.fetch('data').sole.fetch('available')).to be false

    patch "#{path}/#{book.id}/return", as: :json
    expect(response).to have_http_status(:ok)

    get path
    expect(response.parsed_body.fetch('data').sole.fetch('available')).to be true
  end

  it 'returns the full collection without applying pagination parameters' do
    library = create(:library)
    books = create_list(:book, 101, library: library)
    path = "/api/v1/libraries/#{library.id}/books"

    get path
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('data').pluck('id')).to eq(books.map(&:id))

    get path, params: { limit: 1, after_id: books.last.id }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('data').pluck('id')).to eq(books.map(&:id))
  end

  it 'returns an empty collection for a library without books' do
    get "/api/v1/libraries/#{create(:library).id}/books"
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('data')).to eq([])
  end

  it 'no longer exposes copy deletion' do
    book = create(:book)
    delete "/api/v1/libraries/#{book.library_id}/books/#{book.id}/copies/1"
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body.fetch('errors')).to include(a_hash_including('code' => 'route_not_found'))
    expect(book.reload).to be_persisted
  end
end
