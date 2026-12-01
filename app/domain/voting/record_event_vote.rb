class Voting::RecordEventVote
  attr_reader :event_id, :user_id, :direction, :message_id, :correlation_id, :causation_id

  def initialize(event_id:, user_id:, direction:)
    @event_id = event_id
    @user_id = user_id
    @direction = direction
    @message_id = SecureRandom.uuid
  end

  def correlate_with(message)
    @correlation_id = message.correlation_id || message.message_id
    @causation_id = message.message_id
  end
end
