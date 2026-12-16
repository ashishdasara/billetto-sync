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
    scheduler.call(described_class, record)
    perform_enqueued_jobs(only: described_class)
  end

  before do
    clear_enqueued_jobs
    store.append(EventUpvoted.new(event_id: record.event_id, data: record.data))
  end

  after { clear_enqueued_jobs }

  it "subscribes to upvotes" do
    expect(Voting.subscriptions.fetch(described_class)).to eq([ EventUpvoted ])
    expect(store.subscribers_for(EventUpvoted)).to include(described_class)
  end

  it "links the event to the upvoted stream" do
    expect(store).to receive(:deserialize).and_call_original

    run_job

    expect(store.read.stream("EventUpvotedStream").to_a.map(&:event_id)).to eq([ record.event_id ])
  end

  it "keeps a single link when the job is retried" do
    run_job
    run_job

    expect(store.read.stream("EventUpvotedStream").to_a.map(&:event_id)).to eq([ record.event_id ])
  end

  it "accepts a link already committed by another worker" do
    store.link(record.event_id, stream_name: "EventUpvotedStream")

    expect { run_job }.not_to raise_error
    expect(store.read.stream("EventUpvotedStream").count).to eq(1)
  end

  it "does not swallow duplicate errors without a confirmed link" do
    allow(store).to receive(:link).and_raise(RubyEventStore::EventDuplicatedInStream)

    expect { run_job }.to raise_error(RubyEventStore::EventDuplicatedInStream)
  end

  it "propagates other linking failures" do
    allow(store).to receive(:link).and_raise(RubyEventStore::EventNotFound.new(record.event_id))

    expect { run_job }.to raise_error(RubyEventStore::EventNotFound)
  end
end
