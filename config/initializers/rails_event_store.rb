# config/initializers/rails_event_store.rb
Rails.application.configure do
  config.to_prepare do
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