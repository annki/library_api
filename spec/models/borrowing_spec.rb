# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Borrowing, :aggregate_failures, type: :model do
  subject(:borrowing) { build(:borrowing) }

  it { is_expected.to belong_to(:book) }
  it { is_expected.to belong_to(:reader) }
  it { is_expected.to validate_presence_of(:borrowed_at) }
  it { is_expected.to validate_presence_of(:due_on) }

  it 'rejects a reader from another library' do
    borrowing.reader = build(:reader)

    expect(borrowing).not_to be_valid
    expect(borrowing.errors[:reader]).not_to be_empty
  end

  it 'rejects a deadline before checkout' do
    borrowing.due_on = borrowing.borrowed_at.to_date - 1

    expect(borrowing).not_to be_valid
    expect(borrowing.errors[:due_on]).not_to be_empty
  end

  it 'rejects a return before checkout' do
    borrowing.returned_at = borrowing.borrowed_at - 1.second

    expect(borrowing).not_to be_valid
    expect(borrowing.errors[:returned_at]).not_to be_empty
  end

  it 'rejects another active borrowing of the same book' do
    existing = create(:borrowing)
    borrowing.book = existing.book
    borrowing.reader = existing.reader

    expect(borrowing).not_to be_valid
    expect(borrowing.errors[:book_id]).not_to be_empty
  end

  it 'preserves completed borrowings when the same reader borrows the book again' do # rubocop:disable RSpec/ExampleLength
    previous = create(:borrowing, borrowed_at: 1.day.ago, returned_at: Time.current)
    current = create(:borrowing, book: previous.book, reader: previous.reader)

    expect(previous.book.borrowings).to contain_exactly(previous, current)
    expect(previous.reader.borrowings).to contain_exactly(previous, current)
    expect(previous.book.readers.distinct).to contain_exactly(previous.reader)
    expect(previous.reader.books.distinct).to contain_exactly(previous.book)
  end

  %i[book reader].each do |association|
    it "prevents deleting the #{association} and losing borrowing history" do
      saved = create(:borrowing)

      expect(saved.public_send(association).destroy).to be(false)
      expect(described_class.exists?(saved.id)).to be(true)
    end
  end
end
