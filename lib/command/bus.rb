# lib/command/bus.rb
module Command
  class UnregisteredHandlerError < StandardError; end

  class Bus
    def initialize
      @handlers = {}
    end

    def register(command_class, handler)
      @handlers[command_class] = handler
    end

    def call(command)
      command.validate! if command.respond_to?(:validate!)

      ApplicationRecord.transaction do
        if command.is_a?(Command::Executable) && command.respond_to?(:call)
          command.call
        elsif (handler = @handlers[command.class])
          handler.call(command)
        else
          raise UnregisteredHandlerError, "No handler registered for #{command.class}"
        end
      end
    end
  end
end