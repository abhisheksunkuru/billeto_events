require "rails_helper"

RSpec.describe Voting do
  describe Voting::EventUpvoted do
    it "enforces SCHEMA types via .strict" do
      expect {
        described_class.strict(data: { event_id: "not_an_integer", user_id: "user_1" })
      }.to raise_error(ArgumentError, /Invalid type for event_id/)

      expect {
        described_class.strict(data: { event_id: 42 })
      }.to raise_error(ArgumentError, /Missing keys: user_id/)
    end

    it "defines primary EventVotes and secondary UserVotes stream names" do
      fact = described_class.strict(data: { event_id: 42, user_id: "user_abc" })

      expect(fact.stream_names).to eq(["EventVotes$42", "UserVotes$user_abc"])
    end
  end

  describe Voting::EventDownvoted do
    it "defines primary EventVotes and secondary UserVotes stream names" do
      fact = described_class.strict(data: { event_id: 42, user_id: "user_abc" })

      expect(fact.stream_names).to eq(["EventVotes$42", "UserVotes$user_abc"])
    end
  end
end
