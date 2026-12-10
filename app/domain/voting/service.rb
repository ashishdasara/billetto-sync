class Voting::Service
  def call(command)
    event = Event.find(command.event_id)

    event.with_lock do
      vote = event.votes.find_or_initialize_by(user_id: command.user_id)
      previous_direction = vote.direction

      if previous_direction == command.direction
        vote.destroy!
        event_class = EventVoteRemoved
        direction = nil
        result = :removed
      else
        vote.update!(direction: command.direction)
        event_class = command.direction == "up" ? EventUpvoted : EventDownvoted
        direction = command.direction
        result = :recorded
      end

      publish_event(event_class, event, command.user_id, direction, previous_direction)
      result
    end
  end

  private

  def publish_event(event_class, event, user_id, direction, previous_direction)
    fact = event_class.strict(data: {
      event_id: event.id,
      user_id: user_id,
      direction: direction,
      previous_direction: previous_direction
    })
    Rails.configuration.event_store.publish(fact, stream_name: fact.stream_names.first)
  end
end
