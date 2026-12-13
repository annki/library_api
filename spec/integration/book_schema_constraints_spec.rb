# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Book schema constraints' do
  def sql(statement)
    ActiveRecord::Base.connection.execute(statement)
  end

  def inserted_id(table, fields)
    columns = fields.keys.join(', ')
    values = fields.values.map { |value| ActiveRecord::Base.connection.quote(value) }.join(', ')
    sql("INSERT INTO #{table} (#{columns}, created_at, updated_at) VALUES (#{values}, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP) RETURNING id").first.fetch('id')
  end

  def rejected(error, &block)
    expect { ActiveRecord::Base.transaction(requires_new: true, &block) }.to raise_error(error)
  end

  it 'reserves the same BID per library even when quantity is zero' do
    library = inserted_id('libraries', name: 'One')
    inserted_id('books', library_id: library, bid: '001', title: 'Dune', author: 'Herbert', quantity: 0)
    rejected(ActiveRecord::RecordNotUnique) do
      inserted_id('books', library_id: library, bid: '001', title: 'Other', author: 'Other', quantity: 0)
    end
  end

  it 'allows another library and case-distinct BIDs' do
    first = inserted_id('libraries', name: 'One')
    second = inserted_id('libraries', name: 'Two')
    [[first, 'ABC'], [first, 'abc'], [second, 'ABC']].each do |library, bid|
      inserted_id('books', library_id: library, bid: bid, title: 'Dune', author: 'Herbert', quantity: 0)
    end
    expect(sql('SELECT COUNT(*) FROM books').first.fetch('count').to_i).to eq(3)
  end

  it 'rejects orphaned books and copies' do
    rejected(ActiveRecord::InvalidForeignKey) do
      inserted_id('books', library_id: -1, bid: '001', title: 'Dune', author: 'Herbert', quantity: 0)
    end
    rejected(ActiveRecord::InvalidForeignKey) { inserted_id('book_copies', book_id: -1) }
  end

  it 'restricts physical parent deletion and permits active and deleted copies' do
    library = inserted_id('libraries', name: 'One')
    book = inserted_id('books', library_id: library, bid: '001', title: 'Dune', author: 'Herbert', quantity: 1)
    inserted_id('book_copies', book_id: book, deleted: nil)
    inserted_id('book_copies', book_id: book, deleted: Time.current)
    rejected(ActiveRecord::InvalidForeignKey) { sql("DELETE FROM libraries WHERE id = #{library}") }
    rejected(ActiveRecord::InvalidForeignKey) { sql("DELETE FROM books WHERE id = #{book}") }
    expect(sql('SELECT COUNT(*) FROM book_copies').first.fetch('count').to_i).to eq(2)
  end

  it 'rejects negative stored quantity' do
    library = inserted_id('libraries', name: 'One')
    rejected(ActiveRecord::StatementInvalid) do
      inserted_id('books', library_id: library, bid: '001', title: 'Dune', author: 'Herbert', quantity: -1)
    end
  end
end
