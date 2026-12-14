# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Library provisioning' do
  it 'provisions the demo library once in development' do
    allow(Rails).to receive(:env).and_return('development'.inquiry)
    expect { 2.times { load Rails.root.join('db/seeds.rb') } }.to change(Library, :count).by(1)
    expect(Library.find_by!(name: 'Demo Library')).to be_persisted
  end

  it 'seeds ten demo books without duplicating them' do
    allow(Rails).to receive(:env).and_return('development'.inquiry)

    load Rails.root.join('db/seeds.rb')

    library = Library.find_by!(name: 'Demo Library')
    expect(library.books.count).to eq(10)
    expect(library.books.pluck(:bid).uniq.size).to eq(10)

    expect { load Rails.root.join('db/seeds.rb') }.not_to(change do
      [Library.count, Book.count]
    end)
  end

  it 'does not provision demo records outside development' do
    %w[test production].each do |environment|
      allow(Rails).to receive(:env).and_return(environment.inquiry)
      expect { load Rails.root.join('db/seeds.rb') }.not_to change(Library, :count)
    end
  end

  context 'with development demo records' do
    let(:library) { Library.find_by!(name: 'Demo Library') }
    let(:reader) { library.readers.find_by!(email: 'reader@example.com') }

    before do
      allow(Rails).to receive(:env).and_return('development'.inquiry)
      load Rails.root.join('db/seeds.rb')
    end

    it 'seeds a demo reader in the demo library' do
      expect(reader).to have_attributes(full_name: 'Demo Reader', card_number: 100_001)
    end

    it 'does not duplicate the demo membership' do
      expect { load Rails.root.join('db/seeds.rb') }.not_to change(Reader, :count)
    end

    it 'allows the demo reader to borrow a demo book' do
      result = Borrowings::CreateService.call(library: library, book_id: library.books.first.id, reader_id: reader.id)

      expect(result).to have_attributes(success?: true, data: have_attributes(reader: reader))
    end
  end
end
