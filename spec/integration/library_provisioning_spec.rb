# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Library provisioning' do
  it 'provisions the demo library once in development' do
    allow(Rails).to receive(:env).and_return('development'.inquiry)
    expect { 2.times { load Rails.root.join('db/seeds.rb') } }.to change(Library, :count).by(1)
    expect(Library.find_by!(name: 'Demo Library')).to be_persisted
  end

  it 'seeds ten demo books with matching copies without duplicating them' do
    allow(Rails).to receive(:env).and_return('development'.inquiry)

    load Rails.root.join('db/seeds.rb')

    library = Library.find_by!(name: 'Demo Library')
    expect(library.books.count).to eq(10)
    expect(library.books.where('quantity > 1').count).to be > 1
    library.books.each do |book|
      expect(book.quantity).to be >= 1
      expect(book.book_copies.count).to eq(book.quantity)
    end

    expect { load Rails.root.join('db/seeds.rb') }.not_to(change do
      [Library.count, Book.count, BookCopy.count]
    end)
  end

  it 'does not provision demo records outside development' do
    %w[test production].each do |environment|
      allow(Rails).to receive(:env).and_return(environment.inquiry)
      expect { load Rails.root.join('db/seeds.rb') }.not_to change(Library, :count)
    end
  end
end
