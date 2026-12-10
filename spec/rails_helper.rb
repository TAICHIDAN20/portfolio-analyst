require "simplecov"
SimpleCov.start "rails" do
  command_name "RSpec"
  enable_coverage :branch
  skip "/bin/"
  skip "/db/"
  skip "/spec/"
  skip "/features/"
  skip "/config/"
  skip "/app/jobs/application_job.rb"
  skip "/app/mailers/application_mailer.rb"
  group "Models", "app/models"
  group "Controllers", "app/controllers"
  group "Services", "app/services"
  group "Helpers", "app/helpers"
  minimum_coverage line: 80
end

require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"
require "webmock/rspec"

WebMock.disable_net_connect!(allow_localhost: true)

Rails.root.glob("spec/support/**/*.rb").sort_by(&:to_s).each { |f| require f }

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

Shoulda::Matchers.configure do |config|
  config.integrate do |with|
    with.test_framework :rspec
    with.library :rails
  end
end

RSpec.configure do |config|
  config.fixture_paths = [
    Rails.root.join("spec/fixtures")
  ]
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!

  config.include FactoryBot::Syntax::Methods
  config.include Devise::Test::IntegrationHelpers, type: :request
end
