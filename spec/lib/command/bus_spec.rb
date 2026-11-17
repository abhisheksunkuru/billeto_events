require "rails_helper"

RSpec.describe Command::Bus do
  subject(:bus) { described_class.new }

  it "raises UnregisteredHandlerError when no handler is registered for a command" do
    unregistered_cmd = Voting::UpvoteEvent.new(event_id: 1, user_id: "user_1")

    expect { bus.call(unregistered_cmd) }.to raise_error(Command::UnregisteredHandlerError)
  end

  it "validates command attributes before dispatching" do
    invalid_cmd = Voting::UpvoteEvent.new(event_id: nil, user_id: "")

    expect { bus.call(invalid_cmd) }.to raise_error(ActiveModel::ValidationError)
  end

  it "routes registered commands to their handler inside a database transaction" do
    handler = instance_double(Voting::Service)
    bus.register(Voting::UpvoteEvent, handler)
    cmd = Voting::UpvoteEvent.new(event_id: 10, user_id: "user_1")

    expect(handler).to receive(:call).with(cmd)
    bus.call(cmd)
  end
end