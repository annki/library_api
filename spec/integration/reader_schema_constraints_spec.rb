# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Reader, :aggregate_failures do
  let(:connection) { ActiveRecord::Base.connection }
  let(:library) { Library.create!(name: 'North') }
  let(:attributes) do
    { library_id: library.id, card_number: 123_456, full_name: 'Anna Kowalska', email: 'anna@example.com',
      created_at: Time.current, updated_at: Time.current }
  end

  def insert_reader(overrides = {})
    fields = attributes.merge(overrides)
    columns = fields.keys.join(', ')
    values = fields.values.map { |value| connection.quote(value) }.join(', ')
    connection.execute("INSERT INTO readers (#{columns}) VALUES (#{values})")
  end

  def database_write(&block)
    connection.transaction(requires_new: true, &block)
  end

  %i[library_id card_number full_name email created_at updated_at].each do |field|
    it "rejects a null #{field} when model validations are bypassed" do
      expect { database_write { insert_reader(field => nil) } }.to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  it 'persists valid reader details through SQL' do
    insert_reader

    expect(described_class.find_by!(card_number: 123_456)).to have_attributes(
      library_id: library.id, full_name: 'Anna Kowalska', email: 'anna@example.com'
    )
  end

  [100_000, 999_999].each do |card_number|
    it "accepts the six-digit boundary #{card_number}" do
      insert_reader(card_number: card_number)

      expect(described_class.exists?(card_number: card_number)).to be(true)
    end
  end

  [99_999, 1_000_000].each do |card_number|
    it "rejects card number #{card_number} outside the six-digit range" do
      expect { database_write { insert_reader(card_number: card_number) } }
        .to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  it 'rejects duplicate card numbers within a library' do
    insert_reader

    expect { database_write { insert_reader(email: 'other@example.com') } }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it 'rejects duplicate card numbers across libraries' do
    insert_reader
    other_library = Library.create!(name: 'South')

    expect { database_write { insert_reader(library_id: other_library.id, email: 'other@example.com') } }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end

  it 'rejects duplicate emails within a library' do
    insert_reader

    expect { database_write { insert_reader(card_number: 234_567) } }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it 'allows the same email in different libraries with distinct cards' do
    insert_reader
    other_library = Library.create!(name: 'South')
    insert_reader(library_id: other_library.id, card_number: 234_567)

    expect(described_class.where(email: attributes[:email]).pluck(:library_id))
      .to contain_exactly(library.id, other_library.id)
  end

  it 'rejects membership in a nonexistent library' do
    expect { database_write { insert_reader(library_id: -1) } }.to raise_error(ActiveRecord::InvalidForeignKey)
  end

  it 'prevents deleting a library with a reader through SQL' do
    insert_reader

    expect { database_write { connection.execute("DELETE FROM libraries WHERE id = #{library.id}") } }
      .to raise_error(ActiveRecord::InvalidForeignKey)
    expect(Library.exists?(library.id)).to be(true)
  end

  it 'rejects an invalid card update and preserves the stored value' do
    insert_reader

    expect { database_write { connection.execute('UPDATE readers SET card_number = 99999') } }
      .to raise_error(ActiveRecord::StatementInvalid)
    expect(described_class.sole.card_number).to eq(123_456)
  end
end
