class CommandBus
  def initialize(event_store)
    @handlers = Arkency::CommandBus.new
    @correlated = RubyEventStore::CorrelatedCommands.new(event_store, @handlers)
  end

  def register(command_class, handler)
    @handlers.register(command_class, handler)
  end

  def call(command)
    ActiveSupport::Notifications.instrument("command.execute", command: command) do
      ApplicationRecord.transaction { @correlated.call(command) }
    end
  end
end
