class EventLoaderJob < ApplicationJob
  queue_as :default

  def perform(url = nil)
    response_data = Billetto::DataFetcher.new.fetch(url)


    events_data = response_data&.dig("data")
    sync_data(events_data)

    if response_data&.dig("has_more")
      self.class.perform_later(response_data.dig("next_url"))
    end
  end

  private

  def sync_data(events_data)
    events_data.each do |event_data|
      org       = create_or_update_organization(event_data["organization"])
      organizer = create_or_update_organizer(event_data["organiser"])
      category  = category_string(event_data["categorization"])
      location  = location_string(event_data["location"])
      event     = build_event(event_data, category, location, organizer, org)

      event.save!
    rescue ActiveRecord::RecordInvalid => e
      Rails.logger.error("Failed to sync event #{event_data["id"]}: #{e.message}")
    end
  end

  def build_event(event_data, category, location, organizer, org)
    event = Event.find_or_initialize_by(billetto_id: event_data["id"])

    event.assign_attributes(
      object_type:            event_data["object"].strip,
      kind:                   event_data["kind"].strip,
      state:                  event_data["state"].strip,
      title:                  event_data["title"].strip,
      description:            event_data["description"]&.strip,
      url:                    event_data["url"].strip,
      branded_url:            event_data["branded_url"].strip,
      image_link:             event_data["image_link"].strip,
      starts_at:              event_data["startdate"] && DateTime.parse(event_data["startdate"]),
      ends_at:                event_data["enddate"] && DateTime.parse(event_data["enddate"]),
      availability:           event_data["availability"] ? event_data["availability"] : nil,
      minimum_price_cents:    event_data["minimum_price"]["amount_in_cents"].to_i,
      minimum_price_currency: event_data["minimum_price"]["currency"].strip,
      category_name:          category,
      location_name:          location,
      organizer:              organizer,
      organization:           org
    )
    event.save!
    event
  end

  def create_or_update_organization(org_data)
    org = Organization.find_or_create_by!(billetto_id: org_data["id"])
    org
  end

  # Location doesn't have an billetto ID.
  def location_string(location_data)
    [
      location_data["name"]&.strip,
      location_data["address_line"]&.strip,
      location_data["address_line_2"]&.strip,
      location_data["city"]&.strip,
      location_data["postal_code"]&.strip,
      location_data["country"]&.strip,
      location_data["country_code"]&.strip,
      location_data["macroregion"]&.strip,
      location_data["region"]&.strip,
      location_data["subregion"]&.strip,
      location_data.dig("coordinates", "latitude"),
      location_data.dig("coordinates", "longitude")
    ].compact.join(", ")
  end

  def category_string(category_data)
    [
      category_data["category"]&.strip,
      category_data["type"]&.strip
    ].compact.join(", ")
  end

  def create_or_update_organizer(organizer_data)
    organizer = Organizer.find_or_initialize_by(billetto_id: organizer_data["id"])
    organizer.name = organizer_data["name"].strip

    organizer.save!
    organizer
  end
end
