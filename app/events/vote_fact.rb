class VoteFact < RubyEventStore::Event
  SCHEMA = {
    event_id: Integer,
    user_id: String,
    direction: [ String, NilClass ].freeze,
    previous_direction: [ String, NilClass ].freeze
  }.freeze

  def self.strict(data:)
    valid_fields = data.keys.sort == SCHEMA.keys.sort && SCHEMA.all? do |key, types|
      Array(types).any? { |type| data[key].is_a?(type) }
    end
    raise ArgumentError, "Invalid #{name} data" unless valid_fields

    valid_transition = data[:direction] == self::DIRECTION && self::PREVIOUS_DIRECTIONS.include?(data[:previous_direction])
    unless data[:event_id].positive? && data[:user_id].present? && valid_transition
      raise ArgumentError, "Invalid #{name} data"
    end

    new(data: data)
  end

  def stream_names
    [ "Event-#{data.with_indifferent_access.fetch(:event_id)}" ]
  end
end
