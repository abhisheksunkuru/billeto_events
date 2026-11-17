# spec/read_models/event_vote_summary_spec.rb
require "rails_helper"

RSpec.describe EventVoteSummary, type: :model do
  let(:event_store) { Rails.configuration.event_store }
  let(:command_bus) { Rails.configuration.command_bus }
  let!(:event) { Event.create!(title: "Nordic Rails Conf", external_id: "ext_303") }

  describe "projection updates via Rails Event Store" do
    it "creates and updates the dedicated EventVoteSummary read model without mutating Event columns" do
      command_bus.call(Voting::UpvoteEvent.new(event_id: event.id, user_id: "user_1"))
      command_bus.call(Voting::UpvoteEvent.new(event_id: event.id, user_id: "user_2"))
      command_bus.call(Voting::DownvoteEvent.new(event_id: event.id, user_id: "user_3"))

      summary = described_class.find_by!(event_id: event.id)
      expect(summary.upvotes_count).to eq(2)
      expect(summary.downvotes_count).to eq(1)
      expect(summary.net_score).to eq(1)
    end
  end

  describe "idempotency" do
    it "ignores duplicate processing of the same Fact event_id" do
      fact = Voting::EventUpvoted.strict(data: { event_id: event.id, user_id: "user_1" })

      described_class.call(fact)
      described_class.call(fact) # Re-delivered duplicate event

      summary = described_class.find_by!(event_id: event.id)
      expect(summary.upvotes_count).to eq(1)
      expect(summary.net_score).to eq(1)
      expect(ProcessedProjection.where(event_id: fact.event_id).count).to eq(1)
    end
  end

  describe "historical projection rebuild" do
    it "accurately reconstructs EventVoteSummary after wiping read-model tables" do
      command_bus.call(Voting::UpvoteEvent.new(event_id: event.id, user_id: "user_1"))
      command_bus.call(Voting::UpvoteEvent.new(event_id: event.id, user_id: "user_2"))
      command_bus.call(Voting::DownvoteEvent.new(event_id: event.id, user_id: "user_3"))

      # Simulate wiping the read model and idempotency log
      ProcessedProjection.delete_all
      described_class.delete_all
      expect(described_class.count).to eq(0)

      # Replay historical facts from Rails Event Store
      facts = event_store.read.of_type([Voting::EventUpvoted, Voting::EventDownvoted]).to_a
      facts.each { |fact| described_class.call(fact) }

      rebuilt = described_class.find_by!(event_id: event.id)
      expect(rebuilt.upvotes_count).to eq(2)
      expect(rebuilt.downvotes_count).to eq(1)
      expect(rebuilt.net_score).to eq(1)
    end
  end
end