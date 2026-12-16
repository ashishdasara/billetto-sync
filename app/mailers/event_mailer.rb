class EventMailer < ApplicationMailer
  def event_upvoted(event_id, recipient:)
    @event = Event.find(event_id)

    mail(to: recipient, subject: "Event Upvoted")
  end
end
