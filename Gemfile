# frozen_string_literal: true

source 'https://rubygems.org'

gemspec

group :test do
  gem ENV.fetch('NUMO_NARRAY_GEM', 'numo-narray-alt'), require: 'numo/narray'
  gem 'rake'
  gem 'test-unit'
end
