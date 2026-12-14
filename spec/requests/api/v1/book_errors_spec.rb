# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Book creation errors', type: :request do
  def submit(body, library_id: create(:library).id, headers: {})
    post "/api/v1/libraries/#{library_id}/books", params: body,
                                                  headers: { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json' }.merge(headers)
  end

  %w[{broken {} {"book":null} {"book":[]} {"book":"bad"} [] null].each do |body|
    it "rejects malformed or missing book envelope #{body}" do
      submit(body)
      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body.fetch('errors')).to include(a_hash_including('code' => 'invalid_request'))
      expect(Book.count).to eq(0)
    end
  end

  it 'reports all fields for an empty book object' do
    submit('{"book":{}}')
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body.fetch('errors').map do |error|
      error.fetch('field')
    end).to match_array(%w[bid title author])
  end

  it 'preserves invalid raw nested and array values for field errors' do
    submit({ book: { bid: [], title: {}, author: false } }.to_json)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body.fetch('errors')).to include(a_hash_including('field' => 'bid', 'code' => 'invalid_type'),
                                                            a_hash_including('field' => 'title',
                                                                             'code' => 'invalid_type'))
    expect(response.parsed_body.fetch('errors').map do |error|
      error.fetch('field')
    end).to match_array(%w[bid title author])
  end

  it 'returns a structured unknown-library error without creating a library' do
    expect do
      submit('{"book":{"bid":"100001","title":"Dune","author":"Herbert"}}', library_id: -1)
    end.not_to change(Library, :count)
    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body.fetch('errors')).to include(a_hash_including('field' => 'library_id',
                                                                             'code' => 'not_found'))
  end

  it 'returns JSON route errors for missing library context and unmatched paths' do
    ['/api/v1/books', '/api/v1/libraries/books', '/api/v1/unknown'].each do |path|
      post path, params: '{}', headers: { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json' }
      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body.fetch('errors')).to include(a_hash_including('code' => 'route_not_found'))
    end
  end

  it 'rejects non-JSON media types before checking the envelope or library' do
    submit('bad', library_id: -1, headers: { 'CONTENT_TYPE' => 'text/plain' })
    expect(response).to have_http_status(:unsupported_media_type)
    expect(response.parsed_body.fetch('errors').first.fetch('code')).to eq('unsupported_media_type')
  end

  it 'checks the envelope before resolving the library and the library before field validation' do
    submit('{}', library_id: -1)
    expect(response).to have_http_status(:bad_request)
    submit('{"book":{}}', library_id: -1)
    expect(response).to have_http_status(:not_found)
  end

  it 'rejects explicit non-JSON Accept' do
    submit('{"book":{}}', headers: { 'ACCEPT' => 'text/html' })
    expect(response).to have_http_status(:not_acceptable)
    expect(response.parsed_body.fetch('errors').first.fetch('code')).to eq('not_acceptable')
  end

  [nil, '*/*'].each do |accept|
    it "accepts #{accept.inspect} Accept" do
      submit('{"book":{"bid":"100001","title":"Dune","author":"Herbert"}}', headers: { 'ACCEPT' => accept })
      expect(response).to have_http_status(:created)
    end
  end

  it 'allows a corrected request after rejection without manual cleanup' do
    library = create(:library)
    submit('{"book":{"bid":"100001","title":"","author":""}}', library_id: library.id)
    expect(response).to have_http_status(:unprocessable_content)
    submit('{"book":{"bid":"100001","title":"Dune","author":"Herbert"}}', library_id: library.id)
    expect(response).to have_http_status(:created)
    expect(Book.count).to eq(1)
  end

  it 'rejects an invalid envelope before attempting library lookup or book creation' do
    library = create(:library)
    expect(Library).not_to receive(:find)
    expect(Books::CreateService).not_to receive(:call)

    submit('{}', library_id: library.id)
    expect(response).to have_http_status(:bad_request)
    expect(response.parsed_body['errors'].first).to include('code' => 'invalid_request', 'field' => 'book')

    submit('{}', library_id: "#{library.id}abc")
    expect(response).to have_http_status(:bad_request)
  end

  it 'uses Rails lookup semantics for existing library identifiers during creation' do
    library = create(:library)

    ["0#{library.id}", "#{library.id}abc"].each_with_index do |identifier, index|
      submit({ book: { bid: (100_000 + index).to_s, title: 'Dune', author: 'Herbert' } }.to_json,
             library_id: identifier)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body['data']['library_id']).to eq(library.id)
    end
    expect(library.books.count).to eq(2)
  end

  it 'returns not found for an unknown library before validating book fields' do
    expect(Books::CreateService).not_to receive(:call)

    submit('{"book":{}}', library_id: '9223372036854775807')

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body['errors'].first).to include('code' => 'not_found', 'field' => 'library_id')
  end

  [[ActiveRecord::ConnectionNotEstablished, 503, 'database_unavailable', 'Book collection is temporarily unavailable'],
   [ActiveRecord::ConnectionTimeoutError, 503, 'database_unavailable', 'Book collection is temporarily unavailable'],
   [ActiveRecord::ConnectionFailed, 503, 'database_unavailable', 'Book collection is temporarily unavailable'],
   [ActiveRecord::StatementInvalid, 500, 'retrieval_failed',
    'Unable to retrieve book collection']].each do |error, status, code, message|
    it "sanitizes #{error} during creation library lookup without creating records" do
      library = create(:library)
      before = [Book.count, Library.count]
      allow(Library).to receive(:find).and_raise(error, 'SECRET SQL reader@example.com')
      expect(Books::CreateService).not_to receive(:call)

      submit('{"book":{"bid":"100001","title":"Dune","author":"Herbert"}}', library_id: library.id)

      expect(response.status).to eq(status)
      expect(response.parsed_body).to eq('errors' => [{ 'code' => code, 'field' => nil, 'message' => message }])
      expect([Book.count, Library.count]).to eq(before)
    end
  end
end
