# frozen_string_literal: true

require "rails_helper"

RSpec.describe Books::DeleteService do
  include ActiveSupport::Testing::TimeHelpers

  it "marks only the requested book as deleted and preserves its borrowing history" do
    borrowing = create(:borrowing)
    book = borrowing.book
    other = create(:book, library: book.library)

    freeze_time do
      result = described_class.call(library: book.library, book_id: book.id)

      expect(result).to be_success
      expect(result.code).to eq(:deleted)
      expect(Book.find(book.id).deleted).to eq(Time.current)
      expect(borrowing.reload.book).to eq(book)
      expect(other.reload.deleted).to be_nil
      expect(Book.count).to eq(2)
    end
  end

  it "does not delete a book belonging to another library" do
    book = create(:book)

    expect do
      described_class.call(library: create(:library), book_id: book.id)
    end.to raise_error(ActiveRecord::RecordNotFound)
    expect(book.reload.deleted).to be_nil
  end

  it "reports an unknown book" do
    expect do
      described_class.call(library: create(:library), book_id: -1)
    end.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "does not change the original timestamp when deletion is repeated" do
    book = create(:book)
    described_class.call(library: book.library, book_id: book.id)
    deleted_at = book.reload.deleted

    travel 1.day do
      expect(described_class.call(library: book.library, book_id: book.id)).to be_success
      expect(book.reload.deleted).to eq(deleted_at)
    end
  end
end
