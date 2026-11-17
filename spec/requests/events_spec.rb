require "rails_helper"

RSpec.describe "EventsController", type: :request do
  let!(:event) { Event.create!(title: "API Workshop", external_id: "ext_404") }

  context "when user is unauthenticated" do
    it "blocks voting and redirects with sign-in alert" do
      post upvote_event_path(event)

      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("Please sign in to vote.")
      expect(EventVoteSummary.find_by(event_id: event.id)).to be_nil
    end
  end

  context "when user is authenticated via Clerk" do
    before do
      allow_any_instance_of(ApplicationController)
        .to receive(:current_user_id)
        .and_return("user_2clerk_auth_1")
    end

    it "dispatches Voting::UpvoteEvent through Command::Bus and updates the read model" do
      post upvote_event_path(event)

      expect(response).to redirect_to(events_path)
      summary = EventVoteSummary.find_by!(event_id: event.id)
      expect(summary.net_score).to eq(1)
    end

    it "handles duplicate vote attempts gracefully with an alert flash" do
      post upvote_event_path(event)
      post downvote_event_path(event)

      expect(response).to redirect_to(events_path)
      follow_redirect!
      expect(response.body).to include("User has already voted on this event")
      expect(EventVoteSummary.find_by!(event_id: event.id).net_score).to eq(1)
    end
  end
end