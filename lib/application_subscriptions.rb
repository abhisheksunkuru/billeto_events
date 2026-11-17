class ApplicationSubscriptions
  def self.handlers
    {}
      .merge(Voting.subscriptions)
      .merge(ReadModels.subscriptions)
  end
end