class EventMailer < ApplicationMailer

  def event_upvoted(event_id)
    debugger
    @event = Event.find_by(id: event_id)

    mail(to: 'test@mail.com', subject: 'Event Upvoted')
  end
end
