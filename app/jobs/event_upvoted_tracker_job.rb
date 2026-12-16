class EventUpvotedTrackerJob < ApplicationJob
  def perform(payload)
    deserialize_payload = deserialize_event_payload(payload)

    event_store.link(
      [deserialize_payload.event_id],
      stream_name: "EventUpvotedStream",
      expected_version: :any
    )
  rescue RubyEventStore::EventDuplicatedInStream
    raise unless event_store.event_in_stream?(deserialize_payload.event_id, "EventUpvotedStream")

    Rails.logger.info("Upvote #{deserialize_payload.event_id} already linked to EventUpvotedStream")
  end
end
