# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Library, type: :model do
  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to have_many(:books).dependent(:restrict_with_error) }
end
