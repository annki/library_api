# frozen_string_literal: true

class Library < ApplicationRecord
  has_many :books, dependent: :restrict_with_error
  has_many :readers, dependent: :restrict_with_error

  validates :name, presence: true
end
