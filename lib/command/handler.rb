module Command
  module Handler
    extend ActiveSupport::Concern

    class_methods do
      def handles(command_class, method_name)
        @command_routes ||= {}
        @command_routes[command_class] = method_name
      end

      def command_routes
        @command_routes || {}
      end
    end

    def call(command)
      method_name = self.class.command_routes[command.class]
      raise ArgumentError, "Unsupported command: #{command.class}" unless method_name
      send(method_name, command)
    end
  end
end