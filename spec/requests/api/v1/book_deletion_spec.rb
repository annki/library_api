# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Book deletion", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  it "soft deletes a single book, retains related records and hides it from the collection" do
    borrowing = create(:borrowing)
    book = borrowing.book
    other = create(:book, library: book.library)

    delete "/api/v1/libraries/#{book.library_id}/books/#{book.id}"

    expect(response).to have_http_status(:no_content)
    expect(response.body).to be_empty
    expect(book.reload.deleted).to be_present
    expect(borrowing.reload.book).to eq(book)
    expect(other.reload.deleted).to be_nil
    expect(Book.count).to eq(2)

    get "/api/v1/libraries/#{book.library_id}/books"

    expect(response.parsed_body.fetch("data").pluck("id")).to eq([other.id])
  end

  it "returns not found for a book belonging to another library" do
    book = create(:book)
    library = create(:library)

    delete "/api/v1/libraries/#{library.id}/books/#{book.id}"

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body.fetch("errors")).to include(
      a_hash_including("field" => "book_id", "code" => "not_found")
    )
    expect(book.reload.deleted).to be_nil
  end

  it "returns not found for an unknown book" do
    delete "/api/v1/libraries/#{create(:library).id}/books/-1"

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body.fetch("errors")).to include(
      a_hash_including("field" => "book_id", "code" => "not_found")
    )
  end

  it "returns not found for an unknown library" do
    delete "/api/v1/libraries/-1/books/1"

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body.fetch("errors")).to include(
      a_hash_including("field" => "library_id", "code" => "not_found")
    )
  end

  it "allows repeated deletion without changing the deletion timestamp" do
    book = create(:book)
    path = "/api/v1/libraries/#{book.library_id}/books/#{book.id}"
    delete path
    expect(response).to have_http_status(:no_content)
    deleted_at = book.reload.deleted

    travel 1.day do
      delete path
      expect(response).to have_http_status(:no_content)
      expect(book.reload.deleted).to eq(deleted_at)
    end
  end

  it "does not expose bulk deletion" do
    book = create(:book)

    delete "/api/v1/libraries/#{book.library_id}/books"

    expect(response).to have_http_status(:not_found)
    expect(book.reload.deleted).to be_nil
  end
end
