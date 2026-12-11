class EventUpvotedTrackerJob < ApplicationJob
  def perform(payload)
    deserialize_payload = deserialize_event_payload(payload)

    event_store.link(
      [deserialize_payload.event_id],
      stream_name: "EventUpvotedStream",
      expected_version: :any
    )
  end
end
