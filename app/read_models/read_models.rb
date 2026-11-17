module ReadModels
  def self.subscriptions
    [
      EventVoteSummary.subscriptions
    ].reduce(&:merge)
  end
end