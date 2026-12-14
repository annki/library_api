# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Shared API JSON policy', :aggregate_failures, type: :request do
  let(:library) { create(:library) }
  let(:books_path) { "/api/v1/libraries/#{library.id}/books" }

  def expect_json_error(status, code)
    expect(response).to have_http_status(status)
    expect(response.media_type).to eq('application/json')
    expect(response.parsed_body.fetch('errors')).to include(
      a_hash_including('code' => code, 'field' => anything, 'message' => a_kind_of(String))
    )
  end

  def expect_json_success(status, data)
    expect(response).to have_http_status(status)
    expect(response.media_type).to eq('application/json')
    expect(response.parsed_body.fetch('data')).to include(data)
  end

  [nil, 'text/plain', 'application/x-www-form-urlencoded'].each do |content_type|
    it "rejects creation with #{content_type.inspect} Content-Type before library lookup" do
      post '/api/v1/libraries/-1/books', params: '{broken',
                                         headers: { 'CONTENT_TYPE' => content_type }

      expect_json_error(:unsupported_media_type, 'unsupported_media_type')
      expect(Book.count).to eq(0)
    end
  end

  it 'rejects an empty creation request without Content-Type' do
    post books_path, headers: { 'CONTENT_TYPE' => nil }

    expect_json_error(:unsupported_media_type, 'unsupported_media_type')
    expect(Book.count).to eq(0)
  end

  it 'accepts JSON with a charset and returns JSON on creation' do
    post books_path, params: { book: { bid: '100001', title: 'Dune', author: 'Herbert' } }.to_json,
                     headers: { 'CONTENT_TYPE' => 'application/json; charset=utf-8' }

    expect_json_success(:created, 'library_id' => library.id, 'bid' => '100001')
  end

  ['text/plain', 'application/json'].each do |content_type|
    it "rejects non-JSON Accept before parsing #{content_type} or looking up resources" do
      post '/api/v1/libraries/-1/books', params: '{broken',
                                         headers: { 'CONTENT_TYPE' => content_type, 'ACCEPT' => 'text/html' }
      expect_json_error(:not_acceptable, 'not_acceptable')
    end
  end

  [[:bad_request, '{broken'], [:bad_request, '{}'], [:unprocessable_content, '{"book":{}}']].each do |status, body|
    it "returns JSON for #{status} creation errors with #{body}" do
      post books_path, params: body, headers: { 'CONTENT_TYPE' => 'application/json' }

      expect(response).to have_http_status(status)
      expect(response.media_type).to eq('application/json')
      expect(response.parsed_body.fetch('errors')).not_to be_empty
      expect(Book.count).to eq(0)
    end
  end

  it 'returns JSON for missing resources' do
    post '/api/v1/libraries/-1/books', params: '{"book":{}}',
                                       headers: { 'CONTENT_TYPE' => 'application/json' }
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
