class EventUpvotedMailerJob < ApplicationJob
  def perform(payload)
    deserialize_payload = deserialize_event_payload(payload)

    event_id = deserialize_payload.data[:event_id]
    event = Event.find_by(id: event_id)

    if event
      EventMailer.event_upvoted(event_id: event.id).deliver_later!
    end
  end
end
