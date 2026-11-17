module Voting
  class Service
    include Command::Handler

    handles UpvoteEvent, :upvote
    handles DownvoteEvent, :downvote

    def initialize(event_store: Rails.configuration.event_store)
      @event_store = event_store
    end

    private

    attr_reader :event_store

    def upvote(cmd)
      record_vote(EventUpvoted, cmd.event_id, cmd.user_id)
    end

    def downvote(cmd)
      record_vote(EventDownvoted, cmd.event_id, cmd.user_id)
    end

    def record_vote(fact_class, event_id, user_id)
      # Per-user-per-event stream ensures optimistic concurrency control:
      # two simultaneous requests from the same user race on expected_version: :none
      user_event_stream = "UserEventVote$#{user_id}_#{event_id}"
      existing_facts = event_store.read.stream(user_event_stream).to_a

      raise DuplicateVoteError, "User has already voted on this event" if existing_facts.any?

      fact = fact_class.strict(data: { event_id: event_id, user_id: user_id })
      primary_stream, *linked_streams = fact.stream_names

      # Publish to user-event lock stream with optimistic concurrency (:none)
      event_store.publish(fact, stream_name: user_event_stream, expected_version: :none)

      # Link to aggregate event stream and user history stream
      ([primary_stream] + linked_streams).each do |stream|
        event_store.link(fact.event_id, stream_name: stream)
      end
    rescue RubyEventStore::WrongExpectedEventVersion
      raise DuplicateVoteError, "Concurrent vote detected for user #{user_id} on event #{event_id}"
    end
  end
end