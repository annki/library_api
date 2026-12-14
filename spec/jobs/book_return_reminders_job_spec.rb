# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BookReturnRemindersJob, :aggregate_failures, type: :job do
  include ActiveSupport::Testing::TimeHelpers

  around do |example|
    travel_to(Time.zone.local(2026, 12, 14, 9)) { example.run }
  end

  def borrow_due_in(days, **attributes)
    create(:borrowing, borrowed_at: 30.days.ago, due_on: Date.current + days, **attributes)
  end

  it 'logs the email payload three days before the deadline' do # rubocop:disable RSpec/ExampleLength
    borrowing = borrow_due_in(3)
    allow(Rails.logger).to receive(:info)

    described_class.perform_now

    expect(Rails.logger).to have_received(:info).with({
      event: 'book_return_reminder', borrowing_id: borrowing.id,
      to: borrowing.reader.email, subject: 'Library reminder: book due in 3 days',
      body: "Please return #{borrowing.book.title} to #{borrowing.book.library.name} by #{borrowing.due_on.iso8601}."
    }.to_json)
  end

  it 'logs the email payload on the deadline' do # rubocop:disable RSpec/ExampleLength
    borrowing = borrow_due_in(0)
    allow(Rails.logger).to receive(:info)

    described_class.perform_now

    expect(Rails.logger).to have_received(:info).with({
      event: 'book_return_reminder', borrowing_id: borrowing.id,
      to: borrowing.reader.email, subject: 'Library reminder: book due today',
      body: "Please return #{borrowing.book.title} to #{borrowing.book.library.name} by #{borrowing.due_on.iso8601}."
    }.to_json)
  end

  it 'ignores returned books and borrowings outside either reminder date' do # rubocop:disable RSpec/ExampleLength
    borrow_due_in(3, returned_at: Time.current)
    borrow_due_in(0, returned_at: Time.current)
    [-1, 1, 2, 4].each { |days| borrow_due_in(days) }
    allow(Rails.logger).to receive(:info)

    described_class.perform_now

    expect(Rails.logger).not_to have_received(:info).with(include('book_return_reminder'))
  end

  it 'logs each reminder only once even when the job runs again' do # rubocop:disable RSpec/ExampleLength
    borrowing = borrow_due_in(3)
    allow(Rails.logger).to receive(:info)

    2.times { described_class.perform_now }
    travel 3.days
    2.times { described_class.perform_now }

    expect(Rails.logger).to have_received(:info).with(include('book_return_reminder')).twice
    expect(borrowing.reload.reminder_sent_at).to be_present
    expect(borrowing.due_reminder_sent_at).to be_present
  end

  it 'leaves a failed reminder eligible for retry' do
    borrowing = borrow_due_in(3)
    allow(Rails.logger).to receive(:info).and_call_original
    allow(Rails.logger).to receive(:info).with(include('book_return_reminder')).and_raise(IOError)

    expect { described_class.perform_now }.to raise_error(IOError)
    expect(borrowing.reload.reminder_sent_at).to be_nil
  end
end
