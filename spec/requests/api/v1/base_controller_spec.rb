# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Shared API JSON policy', :aggregate_failures, type: :request do
  let(:library) { create(:library) }
  let(:book) { library.books.create!(bid: '001', title: 'Dune', author: 'Herbert', quantity: 1) }
  let(:copy) { book.book_copies.create! }
  let(:books_path) { "/api/v1/libraries/#{library.id}/books" }
  let(:copy_path) { "/api/v1/libraries/#{library.id}/books/#{book.id}/copies/#{copy.id}" }

  def expect_json_error(status, code)
    expect(response).to have_http_status(status)
    expect(response.media_type).to eq('application/json')
    expect(json_body.fetch('errors')).to include(
      a_hash_including('code' => code, 'field' => anything, 'message' => a_kind_of(String))
    )
  end

  def expect_json_success(status, data)
    expect(response).to have_http_status(status)
    expect(response.media_type).to eq('application/json')
    expect(json_body.fetch('data')).to include(data)
  end

  [nil, 'text/plain', 'application/x-www-form-urlencoded'].each do |content_type|
    it "rejects creation with #{content_type.inspect} Content-Type before library lookup" do
      post '/api/v1/libraries/-1/books', params: '{broken',
                                         headers: { 'CONTENT_TYPE' => content_type }

      expect_json_error(:unsupported_media_type, 'unsupported_media_type')
      expect([Book.count, BookCopy.count]).to eq([0, 0])
    end

    it "rejects deletion bodies with #{content_type.inspect} Content-Type without mutation" do
      path = copy_path
      delete path, params: '{broken', headers: { 'CONTENT_TYPE' => content_type }

      expect_json_error(:unsupported_media_type, 'unsupported_media_type')
      expect(copy.reload.deleted).to be_nil
      expect(book.reload.quantity).to eq(1)
    end
  end

  it 'rejects an empty creation request without Content-Type' do
    post books_path, headers: { 'CONTENT_TYPE' => nil }

    expect_json_error(:unsupported_media_type, 'unsupported_media_type')
    expect([Book.count, BookCopy.count]).to eq([0, 0])
  end

  it 'rejects unsupported deletion media types before resource lookup' do
    delete '/api/v1/libraries/-1/books/-1/copies/-1', params: '{broken',
                                                      headers: { 'CONTENT_TYPE' => 'text/plain' }

    expect_json_error(:unsupported_media_type, 'unsupported_media_type')
  end

  it 'accepts JSON with a charset and returns JSON on creation' do
    post books_path, params: { book: { bid: '001', title: 'Dune', author: 'Herbert' } }.to_json,
                     headers: { 'CONTENT_TYPE' => 'application/json; charset=utf-8' }

    expect_json_success(:created, 'library_id' => library.id, 'quantity' => 1)
  end

  [nil, 'application/json', '*/*'].each do |accept|
    it "allows a bodyless deletion and retry with #{accept.inspect} Accept and no Content-Type" do
      path = copy_path
      2.times do
        delete path, headers: { 'CONTENT_TYPE' => nil, 'ACCEPT' => accept }

        expect_json_success(:ok, 'id' => copy.id, 'quantity' => 0)
      end
    end
  end

  ['text/plain', 'application/json'].each do |content_type|
    it "rejects non-JSON Accept before parsing #{content_type} or looking up resources" do
      post '/api/v1/libraries/-1/books', params: '{broken',
                                         headers: { 'CONTENT_TYPE' => content_type, 'ACCEPT' => 'text/html' }
      expect_json_error(:not_acceptable, 'not_acceptable')
    end

    it "rejects non-JSON Accept before parsing #{content_type} or deleting a copy" do
      delete copy_path, params: '{broken',
                        headers: { 'CONTENT_TYPE' => content_type, 'ACCEPT' => 'text/html' }
      expect_json_error(:not_acceptable, 'not_acceptable')
      expect(copy.reload.deleted).to be_nil
      expect(book.reload.quantity).to eq(1)
    end
  end

  [[:bad_request, '{broken'], [:bad_request, '{}'], [:unprocessable_content, '{"book":{}}']].each do |status, body|
    it "returns JSON for #{status} creation errors with #{body}" do
      post books_path, params: body, headers: { 'CONTENT_TYPE' => 'application/json' }

      expect(response).to have_http_status(status)
      expect(response.media_type).to eq('application/json')
      expect(json_body.fetch('errors')).not_to be_empty
      expect([Book.count, BookCopy.count]).to eq([0, 0])
    end
  end

  it 'returns JSON for malformed JSON on deletion without deleting the copy' do
    delete copy_path, params: '{broken', headers: { 'CONTENT_TYPE' => 'application/json' }

    expect_json_error(:bad_request, 'invalid_request')
    expect(copy.reload.deleted).to be_nil
    expect(book.reload.quantity).to eq(1)
  end

  it 'returns JSON for missing resources' do
    post '/api/v1/libraries/-1/books', params: '{"book":{}}',
                                       headers: { 'CONTENT_TYPE' => 'application/json' }
    expect_json_error(:not_found, 'not_found')

    delete '/api/v1/libraries/-1/books/-1/copies/-1'
    expect_json_error(:not_found, 'not_found')
  end

  it 'keeps JSON route errors even when the request body has an unsupported media type' do
    post '/api/v1/unknown', params: '{broken', headers: { 'CONTENT_TYPE' => 'text/plain' }
    expect_json_error(:not_found, 'route_not_found')

    post '/api/v1/unknown', params: '{broken',
                            headers: { 'CONTENT_TYPE' => 'text/plain', 'ACCEPT' => 'text/html' }
    expect_json_error(:not_acceptable, 'not_acceptable')
  end
end
