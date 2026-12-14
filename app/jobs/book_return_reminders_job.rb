# frozen_string_literal: true

# Runs the daily return reminder check through Solid Queue.
class BookReturnRemindersJob < ApplicationJob
  queue_as :default

  def perform
    Borrowings::SendReturnRemindersService.call
  end
end
