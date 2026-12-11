Rails.configuration.to_prepare do
  event_store = RailsEventStore::JSONClient.new

  Voting.subscriptions.each do |handler, events|
    event_store.subscribe(handler, to: events)
  end

  event_store.subscribe(EventUpvotedMailerJob, to: [EventUpvoted])
  event_store.subscribe(EventUpvotedTrackerJob, to: [EventUpvoted])

  Rails.configuration.event_store = event_store

  command_bus = CommandBus.new(event_store)
  command_bus.register(Voting::RecordEventVote, Voting::Service.new)
  Rails.configuration.command_bus = command_bus
end
