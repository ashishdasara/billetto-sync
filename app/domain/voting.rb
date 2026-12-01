module Voting
  def self.subscriptions
    {
      ReadModels::EventVoteCountProjector.new => [ EventUpvoted, EventDownvoted, EventVoteRemoved ]
    }
  end
end
