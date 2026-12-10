require "simplecov"
SimpleCov.start "rails" do
  command_name "Cucumber"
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

require "cucumber/rails"
require "webmock/cucumber"

WebMock.disable_net_connect!(allow_localhost: true)

ActionController::Base.allow_rescue = false

begin
  DatabaseCleaner.strategy = :transaction
rescue NameError
  raise "You need to add database_cleaner to your Gemfile (in the :test group) if you wish to use it."
end

Cucumber::Rails::Database.javascript_strategy = :truncation

Rails.root.glob("spec/factories/**/*.rb").sort_by(&:to_s).each { |f| require f } if FactoryBot.factories.none?
World(FactoryBot::Syntax::Methods)
