# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Borrowings::CreateService do
  self.use_transactional_tests = false

  it 'allows only one of two simultaneous checkouts of the same book' do
    library = create(:library)
    book = create(:book, library: library)
    reader = create(:reader, library: library)
    ready = Queue.new
    start = Queue.new
    workers = Array.new(2) do
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          start.pop
          described_class.call(library: library, book_id: book.id,
                               reader_id: reader.id)
        end
      end
    end
    2.times { ready.pop }
    2.times { start << true }
    results = workers.map(&:value)

    expect(results.map(&:code)).to contain_exactly(:created, :conflict)
    expect(book.borrowings.where(returned_at: nil).count).to eq(1)
  ensure
    workers&.each(&:join)
    Borrowing.where(book_id: book.id).delete_all if book
    book&.destroy!
    reader&.destroy!
    library&.destroy!
  end
end
