# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Book schema constraints' do
  it 'enforces unique BIDs within a library at the database level' do
    book = create(:book)
    expect do
      Book.transaction(requires_new: true) do
        Book.insert_all!([{ library_id: book.library_id, bid: book.bid, title: 'Other', author: 'Other' }])
      end
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it 'allows the same BID in different libraries at the database level' do
    book = create(:book)
    Book.insert_all!([{ library_id: create(:library).id, bid: book.bid, title: 'Other', author: 'Other' }])
    expect(Book.where(bid: book.bid).count).to eq(2)
  end

  it 'allows distinct six-digit BIDs' do
    library = create(:library)
    %w[100001 100002].each { |bid| create(:book, library: library, bid: bid) }
    expect(library.books.count).to eq(2)
  end

  it 'rejects orphaned books' do
    expect do
      Book.transaction(requires_new: true) do
        Book.insert_all!([{ library_id: -1, bid: '100001', title: 'Dune', author: 'Herbert' }])
      end
    end.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it 'restricts library deletion while allowing book deletion' do
    book = create(:book)
    expect do
      Library.transaction(requires_new: true) { Library.where(id: book.library_id).delete_all }
    end.to raise_error(ActiveRecord::InvalidForeignKey)
    expect { book.destroy! }.to change(Book, :count).by(-1)
  end
end
