# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BookCopy, type: :model do
  it { is_expected.to belong_to(:book) }

  it 'hides deleted copies by default while allowing explicit historical lookups' do
    library = Library.create!(name: 'One')
    book = Book.create!(library: library, bid: '001', title: 'Dune', author: 'Herbert', quantity: 1)
    active = described_class.create!(book: book)
    deleted = described_class.create!(book: book, deleted: Time.current)
    expect(described_class.all).to contain_exactly(active)
    expect(book.book_copies).to contain_exactly(active)
    expect { book.book_copies.find(deleted.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(book.book_copies.unscope(where: :deleted).find(deleted.id)).to eq(deleted)
  end
end
