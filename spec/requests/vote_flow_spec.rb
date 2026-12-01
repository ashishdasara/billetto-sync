require "rails_helper"

RSpec.describe "Voting", type: :request do
  let!(:organization) { Organization.create!(billetto_id: 1) }
  let!(:organizer) { Organizer.create!(name: "Organizer") }
  let!(:event) do
    Event.create!(
      billetto_id: 1, object_type: "public_event", kind: "regular", state: "published",
      title: "Comedy", url: "https://example.com", branded_url: "https://example.com",
      image_link: "https://example.com/image.jpg", minimum_price_cents: 100,
      minimum_price_currency: "DKK", organization: organization, organizer: organizer,
      category_name: "Comedy", location_name: "Venue"
    )
  end
  let(:store) { Rails.configuration.event_store }
  let(:stream) { "Event-#{event.id}" }

  def vote(direction, user: "user_1")
    allow_any_instance_of(VotesController).to receive(:clerk).and_return(double(user_id: user))
    post event_votes_path(event), params: { direction: direction }
  end

  it "records, switches and removes votes while projecting counts and showing private history" do
    vote("up")
    expect(response).to redirect_to(root_path)
    expect(flash[:notice]).to eq("Your vote was recorded.")
    expect(event.reload.event_vote_count.up_count).to eq(1)
    vote("down", user: "user_2")
    vote("down")
    expect(flash[:notice]).to eq("Your vote was recorded.")
    expect(event.reload.event_vote_count.attributes.slice("up_count", "down_count")).to eq("up_count" => 0, "down_count" => 2)
    vote("down")
    expect(flash[:notice]).to eq("Your vote was removed.")
    expect(event.reload.event_vote_count.attributes.slice("up_count", "down_count")).to eq("up_count" => 0, "down_count" => 1)
    expect(event.votes.pluck(:user_id, :direction)).to eq([ [ "user_2", "down" ] ])

    facts = store.read.stream(stream).to_a
    expect(facts.map(&:class)).to eq([ EventUpvoted, EventDownvoted, EventDownvoted, EventVoteRemoved ])
    expect(facts.map { |fact| fact.data.with_indifferent_access[:user_id] }).to eq(%w[user_1 user_2 user_1 user_1])
    expect(facts.last.data.with_indifferent_access.slice(:direction, :previous_direction)).to eq(
      "direction" => nil, "previous_direction" => "down"
    )
    expect(facts.last.stream_names).to eq([ stream ])

    get root_path
    buttons = Nokogiri::HTML(response.body).css(".event-voting button").map(&:text)
    expect(buttons[0]).to include("(0)")
    expect(buttons[1]).to include("(1)")
    get event_path(event)
    expect(response.body).to include("Removed a dislike vote")
    expect(response.body).not_to include("user_1", "user_2")
  end

  it "rejects unauthenticated requests without recording anything" do
    allow_any_instance_of(VotesController).to receive(:clerk).and_return(nil)
    expect(Rails.configuration.command_bus).not_to receive(:call)

    post event_votes_path(event), params: { direction: "up" }

    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("Sign in before voting.")
    expect(event.votes).to be_empty
    expect(EventVoteCount.where(event: event)).to be_empty
    expect(store.read.stream(stream).to_a).to be_empty
  end

  it "rejects invalid directions without recording anything" do
    expect(Rails.configuration.command_bus).not_to receive(:call)

    vote("invalid")

    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("Choose an upvote or downvote.")
    expect(event.votes).to be_empty
    expect(EventVoteCount.where(event: event)).to be_empty
    expect(store.read.stream(stream).to_a).to be_empty
  end

  it "switches a downvote to an upvote and removes the upvote" do
    vote("down")
    vote("up")
    expect(event.reload.event_vote_count.attributes.slice("up_count", "down_count")).to eq("up_count" => 1, "down_count" => 0)
    vote("up")

    expect(event.votes).to be_empty
    expect(event.reload.event_vote_count.attributes.slice("up_count", "down_count")).to eq("up_count" => 0, "down_count" => 0)
    expect(store.read.stream(stream).to_a.map(&:class)).to eq([ EventDownvoted, EventUpvoted, EventVoteRemoved ])
    expect(flash[:notice]).to eq("Your vote was removed.")
  end

  it "rolls back the vote and fact if the subscriber fails" do
    vote("up")
    allow(EventVoteCount).to receive(:find_or_create_by!).and_raise("projection failed")

    expect {
      Rails.configuration.command_bus.call(Voting::RecordEventVote.new(event_id: event.id, user_id: "user_1", direction: "down"))
    }.to raise_error("projection failed")
    expect(event.votes.find_by!(user_id: "user_1").direction).to eq("up")
    expect(event.reload.event_vote_count.up_count).to eq(1)
    expect(store.read.stream(stream).to_a.map(&:class)).to eq([ EventUpvoted ])
  end

  it "rolls back a removal if publishing fails" do
    vote("up")
    allow(store).to receive(:publish).and_raise("event store unavailable")

    expect {
      Rails.configuration.command_bus.call(Voting::RecordEventVote.new(event_id: event.id, user_id: "user_1", direction: "up"))
    }.to raise_error("event store unavailable")
    expect(event.votes.find_by!(user_id: "user_1").direction).to eq("up")
    expect(event.reload.event_vote_count.up_count).to eq(1)
  end

  it "keeps existing unpositioned vote history readable when adding new votes" do
    legacy_fact = EventUpvoted.new(data: {
      event_id: event.id, user_id: "user_1", direction: "up", previous_direction: nil
    })
    store.append(legacy_fact, stream_name: stream)
    event.votes.create!(user_id: "user_1", direction: "up")
    event.create_event_vote_count!(up_count: 1)

    vote("down")

    expect(store.read.stream(stream).to_a.map(&:class)).to eq([ EventUpvoted, EventDownvoted ])
    expect(event.reload.event_vote_count.attributes.slice("up_count", "down_count")).to eq("up_count" => 0, "down_count" => 1)
  end

  it "validates the fact schema and transitions" do
    data = { event_id: event.id, user_id: "user_1", direction: "up", previous_direction: nil }
    expect { EventUpvoted.strict(data: data.merge(event_id: "1")) }.to raise_error(ArgumentError)
    expect { EventUpvoted.strict(data: data.merge(user_id: "")) }.to raise_error(ArgumentError)
    expect { EventUpvoted.strict(data: data.except(:direction)) }.to raise_error(ArgumentError)
    expect { EventUpvoted.strict(data: data.merge(previous_direction: "up")) }.to raise_error(ArgumentError)
    expect { EventVoteRemoved.strict(data: data) }.to raise_error(ArgumentError)
  end

  it "correlates and instruments command execution" do
    command = Voting::RecordEventVote.new(event_id: event.id, user_id: "user_1", direction: "up")
    notifications = []
    subscriber = ActiveSupport::Notifications.subscribe("command.execute") { |*args| notifications << args.last }

    begin
      store.with_metadata(correlation_id: "root-id", causation_id: "parent-id") do
        Rails.configuration.command_bus.call(command)
      end
    ensure
      ActiveSupport::Notifications.unsubscribe(subscriber)
    end

    fact = store.read.stream(stream).to_a.last
    expect(command.causation_id).to eq("parent-id")
    expect(fact.correlation_id).to eq("root-id")
    expect(fact.causation_id).to eq(command.message_id)
    expect(notifications.map { |payload| payload[:command] }).to eq([ command ])
  end
end
