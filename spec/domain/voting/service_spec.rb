require "rails_helper"

RSpec.describe Voting::Service do
  let(:event_store) { Rails.configuration.event_store }
  let(:command_bus) { Rails.configuration.command_bus }
  let!(:event) { Event.create!(title: "Copenhagen Ruby Night", external_id: "ext_201") }
  let(:user_id) { "user_2clerk_99" }

  describe "#upvote and #downvote via Command::Bus" do
    it "publishes EventUpvoted to user-event lock stream and links to EventVotes and UserVotes streams" do
      command_bus.call(Voting::UpvoteEvent.new(event_id: event.id, user_id: user_id))

      user_event_facts = event_store.read.stream("UserEventVote$#{user_id}_#{event.id}").to_a
      event_stream_facts = event_store.read.stream("EventVotes$#{event.id}").to_a
      user_stream_facts = event_store.read.stream("UserVotes$#{user_id}").to_a

      expect(user_event_facts.size).to eq(1)
      expect(user_event_facts.first).to be_a(Voting::EventUpvoted)
      expect(user_event_facts.first.data).to eq({ event_id: event.id, user_id: user_id })

      expect(event_stream_facts.map(&:event_id)).to eq([user_event_facts.first.event_id])
      expect(user_stream_facts.map(&:event_id)).to eq([user_event_facts.first.event_id])
    end

    it "prevents the same user from voting twice on the same event" do
      command_bus.call(Voting::UpvoteEvent.new(event_id: event.id, user_id: user_id))

      expect {
        command_bus.call(Voting::DownvoteEvent.new(event_id: event.id, user_id: user_id))
      }.to raise_error(Voting::DuplicateVoteError)
    end

    it "handles optimistic concurrency race conditions safely when WrongExpectedEventVersion is raised" do
      allow(event_store).to receive(:publish).and_raise(RubyEventStore::WrongExpectedEventVersion)

      expect {
        command_bus.call(Voting::UpvoteEvent.new(event_id: event.id, user_id: user_id))
      }.to raise_error(Voting::DuplicateVoteError, /Concurrent vote detected/)
    end
  end
end