# frozen_string_literal: true

require "rails_helper"

RSpec.describe Book, type: :model do
  subject(:book) { build(:book) }

  it { is_expected.to belong_to(:library) }
  it { is_expected.to validate_presence_of(:bid) }
  it { is_expected.to validate_presence_of(:title) }
  it { is_expected.to validate_presence_of(:author) }
  it "rejects duplicate BIDs within a library" do
    existing = create(:book)
    book.assign_attributes(library: existing.library, bid: existing.bid)
    expect(book).not_to be_valid
    expect(book.errors.of_kind?(:bid, :taken)).to be true
  end

  it "trims surrounding Unicode whitespace without changing internal text" do
    book.assign_attributes(bid: "\u00a0100001\u2003", title: "  Dune  Messiah  ", author: "  Frank Herbert\n")
    expect(book).to be_valid
    expect(book.attributes.slice("bid", "title", "author")).to eq(
      "bid" => "100001", "title" => "Dune  Messiah", "author" => "Frank Herbert"
    )
  end

  %w[100000 123456 999999].each do |bid|
    it "accepts the six-digit BID #{bid}" do
      book.bid = bid
      expect(book).to be_valid
    end
  end

  ["000000", "000123", "012345", "12345", "1234567", "ABC123", "12-345", "123.45", "+12345", "１２３４５６",
    "123\n456"].each do |bid|
    it "rejects a BID outside the six-digit number format: #{bid.inspect}" do
      book.bid = bid
      expect(book).not_to be_valid
      expect(book.errors.of_kind?(:bid, :invalid)).to be true
    end
  end

  it "allows another library to use the same BID" do
    book.save!
    other = build(:book, bid: book.bid)
    expect(other).to be_valid
  end

  it "has no copies or quantity field" do
    expect(described_class.reflect_on_association(:book_copies)).to be_nil
    expect(described_class.column_names).not_to include("quantity")
    expect(ActiveRecord::Base.connection.table_exists?(:book_copies)).to be false
  end
end
