module Voting
  class DownvoteEvent
    include Command::Executable
    attribute :event_id, :integer
    attribute :user_id, :string

    validates :event_id, :user_id, presence: true
  end
end