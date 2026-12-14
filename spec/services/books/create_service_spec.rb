# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Books::CreateService do
  def register(library, attributes = {})
    described_class.call(library: library,
                         attributes: { bid: '100001', title: 'Dune',
                                       author: 'Frank Herbert' }.merge(attributes))
  end

  it 'creates a book containing its identity and catalog fields' do
    library = create(:library)
    result = register(library)
    expect(result).to be_success
    book = library.books.find_by!(bid: '100001')
    expect(result.data).to eq(id: book.id, library_id: library.id, bid: '100001', title: 'Dune',
                              author: 'Frank Herbert')
  end

  it 'normalizes Unicode whitespace while preserving internal spacing' do
    result = register(create(:library), bid: "\u00a0100001\u2003", title: '  Dune  Messiah ',
                                        author: " Frank Herbert\n")
    expect(result.data).to include(bid: '100001', title: 'Dune  Messiah', author: 'Frank Herbert')
  end

  it 'ignores removed inventory fields and supplied ownership when creating a book' do
    library = create(:library)
    other = create(:library)

    result = register(library, quantity: -1, deleted: '2026-01-01', copies: [{}],
                               book_copies: [{}], library_id: other.id, id: -1)

    expect(result).to be_success
    expect(library.books.count).to eq(1)
    expect(other.books.count).to eq(0)
    expect(result.data.keys).to match_array(%i[id library_id bid title author])
  end

  it 'checks BID uniqueness only once when creating a valid book' do
    library = create(:library)
    queries = []
    subscriber = lambda do |_name, _start, _finish, _id, payload|
      queries << payload[:sql] if payload[:sql].match?(/SELECT.*FROM "books".*"books"\."bid"/)
    end

    ActiveSupport::Notifications.subscribed(subscriber, 'sql.active_record') do
      expect(register(library)).to be_success
    end

    expect(queries.size).to eq(1)
  end

  it 'allows the same title and author with another BID' do
    library = create(:library)
    expect(register(library)).to be_success
    expect(register(library, bid: '100002')).to be_success
    expect(Book.count).to eq(2)
  end

  it 'rejects normalized duplicate BIDs within a library' do
    library = create(:library)
    register(library)
    result = register(library, bid: ' 100001 ')
    expect(result).to be_failure
    expect(result.errors).to include(a_hash_including(field: 'bid', code: 'taken'))
    expect(Book.count).to eq(1)
    expect(register(library, bid: '100002')).to be_success
  end

  it 'allows the same BID in different libraries' do
    expect(register(create(:library))).to be_success
    expect(register(create(:library))).to be_success
    expect(Book.count).to eq(2)
  end

  %i[bid title author].each do |field|
    [nil, '', " \u00a0 ", 123, false, [], {}].each do |value|
      it "rejects #{field}=#{value.inspect} without creating records" do
        result = register(create(:library), field => value)
        expect(result).to be_failure
        expect(result.errors).to include(a_hash_including(field: field.to_s))
        expect(Book.count).to eq(0)
      end
    end

    it "rejects missing #{field}" do
      result = described_class.call(library: create(:library),
                                    attributes: { bid: '100001', title: 'Dune',
                                                  author: 'Herbert' }.except(field))
      expect(result).to be_failure
      expect(result.errors).to include(a_hash_including(field: field.to_s, code: 'blank'))
    end
  end

  it 'aggregates raw-type and normalized model errors' do
    result = register(create(:library), bid: 123, title: '  ', author: nil)
    expect(result).to be_failure
    expect(result.errors.map { |error| error[:field] }).to match_array(%w[bid title author])
  end

  %w[000000 000123 012345 12345 1234567 ABC123 123.45].each do |bid|
    it "rejects invalid BID #{bid} without creating a book" do
      result = register(create(:library), bid: bid)
      expect(result).to be_failure
      expect(result.errors).to include(a_hash_including(field: 'bid', code: 'invalid',
                                                        message: 'must be a six-digit number without leading zeroes'))
      expect(Book.count).to eq(0)
    end
  end

  it 'propagates a unique-index violation' do
    library = create(:library)
    create(:book, library: library, bid: '100001')
    allow_any_instance_of(Book).to receive(:valid?).and_return(true)
    expect do
      Book.transaction(requires_new: true) { register(library) }
    end.to raise_error(ActiveRecord::RecordNotUnique)
    expect(Book.count).to eq(1)
  end

  it 'does not disguise unrelated database failures as duplicates' do
    allow_any_instance_of(Book).to receive(:save).and_raise(ActiveRecord::RecordNotUnique, 'unrelated constraint')
    expect { register(create(:library)) }.to raise_error(ActiveRecord::RecordNotUnique, 'unrelated constraint')
  end
end
