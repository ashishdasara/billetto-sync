class ApplicationJob < ActiveJob::Base
  # Automatically retry jobs that encountered a deadlock
  # retry_on ActiveRecord::Deadlocked

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError

  def deserialize_event_payload(payload)
    event_store.deserialize(serializer: RubyEventStore::Serializers::YAML, **payload.symbolize_keys)
  end

  private

  def event_store
    @event_store ||= Rails.configuration.event_store
  end
end
