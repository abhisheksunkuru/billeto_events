namespace :projections do
  desc "Rebuild EventVoteSummary read model from historical Rails Event Store facts"
  task rebuild_vote_summaries: :environment do
    event_store = Rails.configuration.event_store
    projector = EventVoteSummary.new

    ApplicationRecord.transaction do
      ProcessedProjection.where(projection_name: "EventVoteSummary").delete_all
      EventVoteSummary.delete_all
      facts = event_store.read.of_type([Voting::EventUpvoted, Voting::EventDownvoted]).to_a
      facts.each { |fact| projector.call(fact) }
      puts "Rebuilt EventVoteSummary from #{facts.size} domain events."
    end
  end
end