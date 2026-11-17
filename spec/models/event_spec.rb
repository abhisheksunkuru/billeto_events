# spec/models/event_spec.rb
require "rails_helper"

RSpec.describe Event, type: :model do
  describe "associations" do
    it "has one event_vote_summary" do
      event = described_class.create!(title: "Meetup", external_id: "ext_505")
      summary = EventVoteSummary.create!(event: event, upvotes_count: 3, downvotes_count: 1, net_score: 2)

      expect(event.reload.event_vote_summary).to eq(summary)
    end
  end

  describe "validations" do
    subject do
      described_class.new(
        title: "Copenhagen Tech Meetup",
        external_id: "ext_billetto_123",
        start_date: 2.days.from_now,
        end_date: 3.days.from_now
      )
    end

    it "is valid with valid attributes" do
      expect(subject).to be_valid
    end

    it "requires title and unique external_id" do
      subject.title = nil
      expect(subject).not_to be_valid

      subject.title = "Valid Title"
      subject.save!
      expect(subject.dup).not_to be_valid
    end

    it "validates end_date is after start_date" do
      subject.end_date = 1.day.from_now
      expect(subject).not_to be_valid
      expect(subject.errors[:end_date]).to include("must be after the start date")
    end
  end
end