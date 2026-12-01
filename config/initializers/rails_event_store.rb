Rails.configuration.to_prepare do
  event_store = RailsEventStore::JSONClient.new
  event_store.subscribe(EventVoteCountProjector.new, to: [ EventUpvoted, EventDownvoted, EventVoteRemoved ])
  Rails.configuration.event_store = event_store

  command_bus = CommandBus.new(event_store)
  command_bus.register(RecordEventVote, RecordEventVoteHandler.new)
  Rails.configuration.command_bus = command_bus
end
