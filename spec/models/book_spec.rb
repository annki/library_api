# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Book, type: :model do
  subject(:book) do
    described_class.new(library: Library.create!(name: 'One'), bid: 'ABC', title: 'Dune', author: 'Herbert',
                        quantity: 0)
  end

  it { is_expected.to belong_to(:library) }
  it { is_expected.to have_many(:book_copies).dependent(:restrict_with_error) }
  it { is_expected.to validate_presence_of(:bid) }
  it { is_expected.to validate_presence_of(:title) }
  it { is_expected.to validate_presence_of(:author) }
  it { is_expected.to validate_length_of(:bid).is_at_most(255) }
  it { is_expected.to validate_uniqueness_of(:bid).scoped_to(:library_id) }

  it {
    expect(subject).to validate_numericality_of(:quantity).only_integer.is_greater_than_or_equal_to(0).is_less_than_or_equal_to(2_147_483_647)
  }

  it 'trims surrounding Unicode whitespace without changing internal text or leading zeroes' do
    book.assign_attributes(bid: "\u00a0001-ABC\u2003", title: '  Dune  Messiah  ', author: "  Frank Herbert\n")
    expect(book).to be_valid
    expect(book.attributes.slice('bid', 'title',
                                 'author')).to eq('bid' => '001-ABC', 'title' => 'Dune  Messiah',
                                                  'author' => 'Frank Herbert')
  end

  it 'allows another library to use the same BID' do
    book.save!
    other = described_class.new(library: Library.create!(name: 'Two'), bid: book.bid, title: book.title,
                                author: book.author, quantity: 0)
    expect(other).to be_valid
  end
end
