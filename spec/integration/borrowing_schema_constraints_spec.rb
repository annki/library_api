# frozen_string_literal: true

require 'rails_helper'

# These writes intentionally bypass validations to exercise database constraints.
# rubocop:disable Rails/SkipsModelValidations
RSpec.describe Borrowing do
  let!(:borrowing) { create(:borrowing) }

  def database_write(&block)
    described_class.transaction(requires_new: true, &block)
  end

  it 'rejects a second active borrowing when validations are bypassed' do
    attributes = borrowing.attributes.except('id')

    expect { database_write { described_class.insert_all!([attributes]) } }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end

  %i[book_id reader_id borrowed_at due_on].each do |field|
    it "rejects a null #{field} when validations are bypassed" do
      expect { database_write { borrowing.update_columns(field => nil) } }
        .to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  %i[book reader].each do |association|
    it "prevents deleting the #{association} when callbacks are bypassed" do
      expect { database_write { borrowing.public_send(association).delete } }
        .to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end

  it 'rejects a deadline before checkout when validations are bypassed' do
    expect { database_write { borrowing.update_columns(due_on: borrowing.borrowed_at.to_date - 1) } }
      .to raise_error(ActiveRecord::StatementInvalid)
  end

  it 'rejects a return before checkout when validations are bypassed' do
    expect { database_write { borrowing.update_columns(returned_at: borrowing.borrowed_at - 1.second) } }
      .to raise_error(ActiveRecord::StatementInvalid)
  end
end
# rubocop:enable Rails/SkipsModelValidations
