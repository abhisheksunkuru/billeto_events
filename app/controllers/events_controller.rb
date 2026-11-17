# app/controllers/events_controller.rb
class EventsController < ApplicationController
  before_action :require_authenticated_user!, only: [:upvote, :downvote]

  def index
    @events = Event.includes(:event_vote_summary).order(start_date: :asc)
  end

  def upvote
    command_bus.call(Voting::UpvoteEvent.new(event_id: params[:id], user_id: current_user_id))
    redirect_back fallback_location: events_path, notice: "Upvoted!"
  rescue Voting::DuplicateVoteError => e
    redirect_back fallback_location: events_path, alert: e.message
  end

  def downvote
    command_bus.call(Voting::DownvoteEvent.new(event_id: params[:id], user_id: current_user_id))
    redirect_back fallback_location: events_path, notice: "Downvoted!"
  rescue Voting::DuplicateVoteError => e
    redirect_back fallback_location: events_path, alert: e.message
  end

  private

  def command_bus
    Rails.configuration.command_bus
  end
end