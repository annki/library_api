# frozen_string_literal: true

# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

if Rails.env.development?
  library = Library.find_or_create_by!(name: 'Demo Library')

  [
    ['DEMO-001', 'Pride and Prejudice', 'Jane Austen', 3],
    ['DEMO-002', 'Jane Eyre', 'Charlotte Brontë', 2],
    ['DEMO-003', 'Frankenstein', 'Mary Shelley', 1],
    ['DEMO-004', 'Dracula', 'Bram Stoker', 2],
    ['DEMO-005', 'Moby-Dick', 'Herman Melville', 1],
    ['DEMO-006', 'Little Women', 'Louisa May Alcott', 3],
    ['DEMO-007', 'The Adventures of Sherlock Holmes', 'Arthur Conan Doyle', 2],
    ['DEMO-008', 'The Time Machine', 'H. G. Wells', 1],
    ['DEMO-009', 'The Secret Garden', 'Frances Hodgson Burnett', 1],
    ['DEMO-010', "Alice's Adventures in Wonderland", 'Lewis Carroll', 2]
  ].each do |bid, title, author, quantity|
    next if library.books.exists?(bid: bid)

    result = Books::CreateService.call(library: library,
                                       attributes: { bid: bid, title: title,
                                                     author: author, quantity: quantity })
    raise "Failed to seed #{bid}: #{result.errors.inspect}" unless result.success?
  end
end
