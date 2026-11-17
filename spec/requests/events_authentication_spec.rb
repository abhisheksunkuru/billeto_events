# spec/requests/events_authentication_spec.rb
require "rails_helper"

RSpec.describe "Events Voting Authentication", type: :request do
  let!(:event) { Event.create!(title: "Outdoor Concert", external_id: "ext_456") }

  context "when user is unauthenticated" do
    it "redirects upvote to root with an alert" do
      post upvote_event_path(event)

      expect(response).to redirect_to(root_path)
      follow_redirect!
      expect(response.body).to include("Please sign in to vote.")
      expect(EventVoteSummary.find_by(event_id: event.id)).to be_nil
    end

    it "redirects downvote to root with an alert" do
      post downvote_event_path(event)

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
        .and_return("user_clerk_test_99")
    end

    it "permits voting and redirects back to events index" do
      post upvote_event_path(event)

      expect(response).to redirect_to(events_path)
      summary = EventVoteSummary.find_by!(event_id: event.id)
      expect(summary.upvotes_count).to eq(1)
      expect(summary.net_score).to eq(1)
    end
  end
end