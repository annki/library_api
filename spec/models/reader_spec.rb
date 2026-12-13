# frozen_string_literal: true

# Keep setup, attempted write, and persisted-state assertions together per behavior.
# rubocop:disable RSpec/ExampleLength

require 'rails_helper'

RSpec.describe Reader, :aggregate_failures do
  subject(:reader) { build(:reader) }

  it 'saves and retrieves a reader with its library and details' do
    library = create(:library)
    saved = library.readers.create!(card_number: 123_456, full_name: 'Anna', email: 'anna@example.com')
    expect(described_class.find(saved.id)).to have_attributes(library: library, card_number: 123_456,
                                                              full_name: 'Anna', email: 'anna@example.com')
    expect(library.readers).to contain_exactly(saved)
    expect(described_class.find_by!(card_number: 123_456)).to eq(saved)
  end

  %i[card_number full_name email].each do |field|
    it "rejects missing #{field} with a field error and no new record" do
      reader.public_send("#{field}=", nil)
      expect { expect(reader.save).to be(false) }.not_to change(described_class, :count)
      expect(reader.errors[field]).not_to be_empty
    end
  end

  it 'rejects missing library membership' do
    reader.library = nil
    expect(reader).not_to be_valid
    expect(reader.errors[:library]).not_to be_empty
  end

  it 'rejects nonexistent libraries' do
    reader.library_id = -1
    expect(reader).not_to be_valid
    expect(reader.errors[:library]).not_to be_empty
  end

  it 'permits valid membership changes and unchanged re-saves' do
    reader.save!
    other = create(:library)
    expect(reader.update(library: other)).to be(true)
    expect(reader.reload.library).to eq(other)
    expect(reader.save).to be(true)
  end

  it 'preserves saved membership on an invalid update' do
    reader.save!
    previous = reader.library_id
    expect(reader.update(library_id: -1)).to be(false)
    expect(reader.errors[:library]).not_to be_empty
    expect(reader.reload.library_id).to eq(previous)
  end

  describe 'email rules' do
    it 'trims boundary whitespace and stores lowercase email' do
      reader.email = " \u00a0Reader@Example.com\u2003\n"
      reader.save!
      expect(reader.reload.email).to eq('reader@example.com')
    end

    ['', ' ', 'reader', '@example.com', 'reader@', 'a@@b', 'a b@c', "a\u2003b@c"].each do |email|
      it "rejects malformed email #{email.inspect} before saving" do
        reader.email = email
        expect { expect(reader.save).to be(false) }.not_to change(described_class, :count)
        expect(reader.errors[:email]).not_to be_empty
      end
    end

    it 'normalizes non-ASCII uppercase and rejects a duplicate within the library', requirement: 'FR-006' do
      existing = create(:reader, email: 'é@example.com')
      reader.assign_attributes(library: existing.library, email: 'É@EXAMPLE.COM')
      expect(reader.email).to eq('é@example.com')
      expect(reader.save).to be(false)
      expect(reader.errors[:email]).not_to be_empty
    end

    it 'accepts the specified simple syntax without requiring a dotted domain' do
      reader.email = 'a@b'
      expect(reader.save).to be(true)
    end

    ['reader@example.com', 'READER@EXAMPLE.COM', " \u00a0Reader@example.com\u2003"].each do |email|
      it "rejects same-library duplicate #{email.inspect} with a field error" do
        existing = create(:reader, email: 'reader@example.com')
        reader.assign_attributes(library: existing.library, email: email)
        expect { expect(reader.save).to be(false) }.not_to change(described_class, :count)
        expect(reader.errors[:email]).not_to be_empty
        expect(existing.reload.email).to eq('reader@example.com')
      end
    end

    it 'allows the same email in another library with a different card' do
      existing = create(:reader, email: 'reader@example.com')
      reader.email = existing.email
      expect(reader.save).to be(true)
      expect(reader.reload.library_id).not_to eq(existing.library_id)
      expect(reader.card_number).not_to eq(existing.card_number)
    end

    it 'preserves saved email on a conflicting update and permits unchanged saves' do
      existing = create(:reader)
      reader.library = existing.library
      reader.save!
      previous = reader.email
      expect(reader.update(email: existing.email)).to be(false)
      expect(reader.errors[:email]).not_to be_empty
      expect(reader.reload.email).to eq(previous)
      expect(reader.save).to be(true)
    end

    it 'rejects moving into a library where the email is already used' do
      existing = create(:reader)
      reader.email = existing.email
      reader.save!
      previous = reader.library_id
      expect(reader.update(library: existing.library)).to be(false)
      expect(reader.errors[:email]).not_to be_empty
      expect(reader.reload.library_id).to eq(previous)
    end

    it 'rejects sequential repeated creation without changing the existing reader' do
      reader.save!
      repeated = build(:reader, library: reader.library, email: reader.email)
      expect { expect(repeated.save).to be(false) }.not_to change(described_class, :count)
      expect(repeated.errors[:email]).not_to be_empty
    end
  end

  describe 'card numbers' do
    [100_000, 999_999, '123456'].each do |card|
      it "accepts the unused six-digit value #{card.inspect}" do
        reader.card_number = card
        expect(reader.save).to be(true)
        expect(reader.reload.card_number).to eq(card.to_i)
      end
    end

    [nil, 99_999, 1_000_000, 123_456.9, 123_456.0, '123456x', '012345', '0123456', '+123456',
     ' 123456 ', '1e5', true, false, []].each do |card|
      it "rejects malformed original card input #{card.inspect}" do
        reader.card_number = card
        expect { expect(reader.save).to be(false) }.not_to change(described_class, :count)
        expect(reader.errors[:card_number]).not_to be_empty
      end
    end

    [true, false].each do |same_library|
      it "rejects a card used #{same_library ? 'in the same' : 'in another'} library" do
        existing = create(:reader)
        reader.assign_attributes(card_number: existing.card_number)
        reader.library = existing.library if same_library
        expect { expect(reader.save).to be(false) }.not_to change(described_class, :count)
        expect(reader.errors[:card_number]).not_to be_empty
      end
    end

    it 'preserves saved cards on duplicate updates' do
      existing = create(:reader)
      reader.save!
      previous = reader.card_number
      expect(reader.update(card_number: existing.card_number)).to be(false)
      expect(reader.errors[:card_number]).not_to be_empty
      expect(reader.reload.card_number).to eq(previous)
      expect(reader.save).to be(true)
    end

    it 'preserves saved cards on malformed updates' do
      reader.save!
      previous = reader.card_number
      expect(reader.update(card_number: '123456x')).to be(false)
      expect(reader.errors[:card_number]).not_to be_empty
      expect(reader.reload.card_number).to eq(previous)
    end

    it 'rejects sequential card reuse even with a different library and email' do
      reader.save!
      repeated = build(:reader, card_number: reader.card_number)
      expect { expect(repeated.save).to be(false) }.not_to change(described_class, :count)
      expect(repeated.errors[:card_number]).not_to be_empty
    end
  end

  describe 'full names' do
    ['Anna', 'Łukasz Żółć', '李', 'Anna  Kowalska'].each do |name|
      it "accepts and preserves #{name.inspect}" do
        reader.full_name = name
        reader.save!
        expect(reader.reload.full_name).to eq(name)
      end
    end

    it 'trims Unicode boundaries and preserves internal spaces alongside email normalization' do
      reader.assign_attributes(full_name: "\u0085\u00a0 Anna  Kowalska\u2003\u3000", email: ' READER@EXAMPLE.COM ')
      reader.save!
      expect(reader.reload).to have_attributes(full_name: 'Anna  Kowalska', email: 'reader@example.com')
    end

    [nil, '', ' ', "\t\n", "\u00a0\u2003", "\u0085\u3000"].each do |name|
      it "rejects blank name #{name.inspect} and retains the previously saved name" do
        reader.save!
        previous = reader.full_name
        expect(reader.update(full_name: name)).to be(false)
        expect(reader.errors[:full_name]).not_to be_empty
        expect(reader.reload.full_name).to eq(previous)
      end
    end
  end
end

# rubocop:enable RSpec/ExampleLength
