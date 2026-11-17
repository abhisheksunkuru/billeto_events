# spec/rails_helper.rb
require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"

RSpec.configure do |config|
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!

  config.before(:each) do
    event_store = RailsEventStore::JSONClient.new
    Rails.configuration.event_store = event_store

    ApplicationSubscriptions.handlers.each do |subscriber, events|
      event_store.subscribe(subscriber, to: events)
    end

    command_bus = Command::Bus.new
    voting_service = Voting::Service.new(event_store: event_store)
    command_bus.register(Voting::UpvoteEvent, voting_service)
    command_bus.register(Voting::DownvoteEvent, voting_service)
    Rails.configuration.command_bus = command_bus
  end
end