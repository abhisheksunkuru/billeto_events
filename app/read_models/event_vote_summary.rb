# app/read_models/event_vote_summary.rb
class EventVoteSummary < ApplicationRecord
  self.table_name = "event_vote_summaries"
  belongs_to :event

  def self.subscriptions
    {
      self => [Voting::EventUpvoted, Voting::EventDownvoted]
    }
  end

  def self.call(fact)
    ApplicationRecord.transaction do
      return if ProcessedProjection.exists?(projection_name: name, event_id: fact.event_id)

      ProcessedProjection.create!(projection_name: name, event_id: fact.event_id)

      summary = find_or_create_by!(event_id: fact.data.fetch(:event_id))
      summary.lock!

      case fact
      when Voting::EventUpvoted
        summary.upvotes_count += 1
      when Voting::EventDownvoted
        summary.downvotes_count += 1
      end

      summary.net_score = summary.upvotes_count - summary.downvotes_count
      summary.save!
    end
  rescue ActiveRecord::RecordNotUnique
    nil
  end
end