require "rails_helper"

RSpec.describe ApplicationSubscriptions do
  describe ".handlers" do
    it "registers EventVoteSummary for Voting::EventUpvoted and Voting::EventDownvoted" do
      handlers = described_class.handlers

      expect(handlers[EventVoteSummary]).to contain_exactly(
        Voting::EventUpvoted,
        Voting::EventDownvoted
      )
    end
  end
end