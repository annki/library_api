class BookCopy < ApplicationRecord
  belongs_to :book

  default_scope { where(deleted: nil) }
end
