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

  library.readers.find_or_create_by!(email: 'reader@example.com') do |reader|
    reader.card_number = 100_001
    reader.full_name = 'Demo Reader'
  end

  [
    ['100001', 'Pride and Prejudice', 'Jane Austen'],
    ['100002', 'Jane Eyre', 'Charlotte Brontë'],
    ['100003', 'Frankenstein', 'Mary Shelley'],
    ['100004', 'Dracula', 'Bram Stoker'],
    ['100005', 'Moby-Dick', 'Herman Melville'],
    ['100006', 'Little Women', 'Louisa May Alcott'],
    ['100007', 'The Adventures of Sherlock Holmes', 'Arthur Conan Doyle'],
    ['100008', 'The Time Machine', 'H. G. Wells'],
    ['100009', 'The Secret Garden', 'Frances Hodgson Burnett'],
    ['100010', "Alice's Adventures in Wonderland", 'Lewis Carroll']
  ].each do |bid, title, author|
    next if library.books.exists?(bid: bid)

    result = Books::CreateService.call(library: library,
                                       attributes: { bid: bid, title: title,
                                                     author: author })
    raise "Failed to seed #{bid}: #{result.errors.inspect}" unless result.success?
  end
end
