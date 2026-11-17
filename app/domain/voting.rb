module Voting
  DuplicateVoteError = Class.new(StandardError)

  class EventUpvoted < Fact
    SCHEMA = {
      event_id: Integer,
      user_id: String
    }.freeze

    def stream_names
      [
        "EventVotes$#{data.fetch(:event_id)}",
        "UserVotes$#{data.fetch(:user_id)}"
      ]
    end
  end

  class EventDownvoted < Fact
    SCHEMA = {
      event_id: Integer,
      user_id: String
    }.freeze

    def stream_names
      [
        "EventVotes$#{data.fetch(:event_id)}",
        "UserVotes$#{data.fetch(:user_id)}"
      ]
    end
  end

  def self.subscriptions
    {}
  end
end