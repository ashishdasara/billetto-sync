require "rails_helper"

RSpec.describe EventUpvotedMailerJob, type: :job do
  include ActiveJob::TestHelper

  let(:store) { Rails.configuration.event_store }
  let(:scheduler) { RailsEventStore::ActiveJobScheduler.new(serializer: RubyEventStore::Serializers::YAML) }
  let(:record) do
    time = Time.current
    RubyEventStore::Record.new(
      event_id: SecureRandom.uuid, event_type: "EventUpvoted",
      data: { event_id: 123, user_id: "user_1", direction: "up", previous_direction: nil },
      metadata: {}, timestamp: time, valid_at: time
    )
  end
  let(:delivery) { instance_double(ActionMailer::MessageDelivery, deliver_later!: true) }

  def run_job
    perform_enqueued_jobs { scheduler.call(described_class, record) }
  end

  it "subscribes to upvotes" do
    expect(store.subscribers_for(EventUpvoted)).to include(described_class)
  end

  it "deserializes the scheduled event and sends the mail for an existing event" do
    event = instance_double(Event, id: 123)
    allow(Event).to receive(:find_by).with(id: 123).and_return(event)

    expect(store).to receive(:deserialize).and_call_original
    expect(EventMailer).to receive(:event_upvoted).with(event_id: 123).and_return(delivery)

    run_job

    expect(delivery).to have_received(:deliver_later!)
  end

  it "does not send mail when the event no longer exists" do
    allow(Event).to receive(:find_by).with(id: 123).and_return(nil)

    expect(EventMailer).not_to receive(:event_upvoted)

    run_job
  end
end
