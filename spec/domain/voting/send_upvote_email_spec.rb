require "rails_helper"

RSpec.describe Voting::SendUpvoteEmail, type: :job do
  include ActiveJob::TestHelper

  let(:store) { Rails.configuration.event_store }
  let!(:event) do
    Event.create!(
      billetto_id: 1, object_type: "public_event", kind: "regular", state: "published",
      title: "Comedy", url: "https://example.com", branded_url: "https://example.com",
      image_link: "https://example.com/image.jpg", minimum_price_cents: 100,
      minimum_price_currency: "DKK", organization: Organization.create!(billetto_id: 1),
      organizer: Organizer.create!(name: "Organizer"), category_name: "Comedy", location_name: "Venue"
    )
  end
  let(:fact) do
    EventUpvoted.strict(data: {
      event_id: event.id, user_id: "user_1", direction: "up", previous_direction: nil
    })
  end
  let(:primary_email) do
    instance_double(Clerk::Models::Components::EmailAddress, id: "email_primary", email_address: "voter@example.com")
  end
  let(:secondary_email) do
    instance_double(Clerk::Models::Components::EmailAddress, id: "email_secondary", email_address: "other@example.com")
  end
  let(:user) do
    instance_double(Clerk::Models::Components::User,
      primary_email_address_id: "email_primary", email_addresses: [ secondary_email, primary_email ])
  end
  let(:users) { instance_double(Clerk::Users) }

  before do
    clear_enqueued_jobs
    ActionMailer::Base.deliveries.clear
    allow(Clerk::SDK).to receive(:new).and_return(instance_double(Clerk::SDK, users: users))
    allow(users).to receive(:get).with(user_id: "user_1")
      .and_return(instance_double(Clerk::Models::Operations::GetUserResponse, user: user))
  end

  after do
    clear_enqueued_jobs
    ActionMailer::Base.deliveries.clear
  end

  def run_job
    store.publish(fact, stream_name: fact.stream_names.first)
    perform_enqueued_jobs(only: described_class)
  end

  it "registers the async handler through Voting" do
    expect(Voting.subscriptions.fetch(described_class)).to eq([ EventUpvoted ])
    expect(store.subscribers_for(EventUpvoted)).to include(described_class)
  end

  it "publishes, deserializes and delivers real mail to the voter's primary email" do
    expect(store).to receive(:deserialize).and_call_original

    run_job

    expect(ActionMailer::Base.deliveries.size).to eq(1)
    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq([ "voter@example.com" ])
    expect(mail.subject).to eq("Event Upvoted")
    expect(mail.body.encoded).to include("Comedy")
  end

  it "does not contact Clerk or deliver mail until the subscriber runs" do
    store.publish(fact, stream_name: fact.stream_names.first)

    expect(enqueued_jobs.map { |job| job[:job] }).to include(described_class)
    expect(users).not_to have_received(:get)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "does not send mail when the event no longer exists" do
    store.publish(fact, stream_name: fact.stream_names.first)
    event.destroy!

    perform_enqueued_jobs(only: described_class)

    expect(users).not_to have_received(:get)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "skips instead of falling back to a secondary address" do
    allow(user).to receive(:primary_email_address_id).and_return(nil)

    run_job
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "skips when the primary email has no address" do
    allow(primary_email).to receive(:email_address).and_return(nil)

    run_job
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "skips if Clerk returns no user" do
    allow(users).to receive(:get).with(user_id: "user_1")
      .and_return(instance_double(Clerk::Models::Operations::GetUserResponse, user: nil))

    run_job
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "propagates Clerk failures without sending mail" do
    allow(users).to receive(:get).and_raise(Timeout::Error, "Clerk unavailable")

    expect { run_job }.to raise_error(Timeout::Error, "Clerk unavailable")
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "propagates delivery failures to the async job" do
    allow_any_instance_of(Mail::Message).to receive(:deliver!).and_raise(IOError, "delivery failed")

    expect { run_job }.to raise_error(IOError, "delivery failed")
  end
end
