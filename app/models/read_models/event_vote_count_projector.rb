class ReadModels::EventVoteCountProjector
  def call(fact)
    data = fact.data.with_indifferent_access
    count = EventVoteCount.find_or_create_by!(event_id: data.fetch(:event_id))

    count.with_lock do
      previous_direction = data.fetch(:previous_direction)
      direction = data.fetch(:direction)
      count.public_send("#{previous_direction}_count=", count.public_send("#{previous_direction}_count") - 1) if previous_direction
      count.public_send("#{direction}_count=", count.public_send("#{direction}_count") + 1) if direction
      count.save!
    end
  end
end
