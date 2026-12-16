module Voting
  def self.subscriptions
    {
      ReadModels::EventVoteCountProjector.new => [ EventUpvoted, EventDownvoted, EventVoteRemoved ],
      SendUpvoteEmail => [ EventUpvoted ],
      EventUpvotedTrackerJob => [ EventUpvoted ]
    }
  end
end
