source "https://rubygems.org"

gem "rails", "~> 8.1.4", ">= 8.1.4.1"
gem "propshaft"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "devise", "~> 5.0"
gem "tzinfo-data", platforms: %i[ windows jruby ]
gem "bootsnap", require: false

group :development, :test do
  gem "sqlite3", ">= 2.1"
  gem "rspec-rails", "~> 8.1"
  gem "factory_bot_rails", "~> 6.5"
  gem "faker", "~> 3.8"
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "bundler-audit", require: false
  gem "brakeman", require: false
end

group :development do
  gem "web-console"
end

group :test do
  gem "cucumber-rails", "~> 4.2", require: false
  gem "database_cleaner-active_record", "~> 2.2"
  gem "capybara", "~> 3.40"
  gem "shoulda-matchers", "~> 8.0"
  gem "simplecov", "~> 1.3", require: false
  gem "webmock", "~> 4.4", require: false
end
