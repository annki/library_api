# frozen_string_literal: true

Rails.application.config.generators do |generate|
  generate.test_framework :rspec
  generate.fixture_replacement :factory_bot, dir: 'spec/factories'
  generate.system_tests = nil
end
