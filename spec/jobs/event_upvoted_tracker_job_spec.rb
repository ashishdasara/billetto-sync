require "rails_helper"

RSpec.describe EventUpvotedTrackerJob, type: :job do
  include ActiveJob::TestHelper

  let(:store) { Rails.configuration.event_store }
  let(:scheduler) { RailsEventStore::ActiveJobScheduler.new(serializer: RubyEventStore::Serializers::YAML) }
  let(:record) do
    time = Time.current
    RubyEventStore::Record.new(
      event_id: SecureRandom.uuid,
      event_type: "EventUpvoted",
      data: {
        event_id: 123,
        user_id: "user_1",
        direction: "up",
        previous_direction: nil
      },
      metadata: {},
      timestamp: time,
      valid_at: time
    )
  end

  def run_job
    perform_enqueued_jobs { scheduler.call(described_class, record) }
  end

  it "subscribes to upvotes" do
    expect(store.subscribers_for(EventUpvoted)).to include(described_class)
  end

  it "links the event to the upvoted stream" do
    expect(store).to receive(:deserialize).and_call_original
    expect(store).to receive(:link).with(
      [record.event_id],
      stream_name: "EventUpvotedStream",
      expected_version: :any
    )

    run_job
  end
end
