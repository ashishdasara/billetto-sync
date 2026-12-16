class Voting::SendUpvoteEmail < ApplicationJob
  def perform(payload)
    deserialized_payload = deserialize_event_payload(payload)

    event = Event.find_by(id: deserialized_payload.data.fetch(:event_id))
    return unless event

    # Better way would be to record users' data on login/signup to avoid 3rd party calls. Calling Clerk::SDK for now.
    user = Clerk::SDK.new.users.get(user_id: deserialized_payload.data.fetch(:user_id)).user
    return unless user

    recipient = user.email_addresses.find { |email| email.id == user.primary_email_address_id }&.email_address
    return unless recipient

    EventMailer.event_upvoted(event.id, recipient: recipient).deliver_now!
  end
end
