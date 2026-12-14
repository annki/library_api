# frozen_string_literal: true

require "rails_helper"

RSpec.describe Library, :aggregate_failures, type: :model do
  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to have_many(:books).dependent(:restrict_with_error) }
  it { is_expected.to have_many(:readers).dependent(:restrict_with_error) }

  it "rejects destroying a library with readers and preserves both records" do
    reader = create(:reader)
    library = reader.library
    expect(library.destroy).to be(false)
    expect(library.errors[:base]).not_to be_empty
    expect(reader.reload.library).to eq(library.reload)
  end

  it "raises a model deletion error for a library with readers" do
    reader = create(:reader)
    expect { reader.library.destroy! }.to raise_error(ActiveRecord::RecordNotDestroyed)
    expect(reader.reload.library).to be_persisted
  end

  it "retains deletion protection for libraries with books" do
    book = create(:book)
    expect(book.library.destroy).to be(false)
    expect(book.reload.library).to be_persisted
  end
end
