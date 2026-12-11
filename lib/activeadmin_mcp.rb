require_relative "activeadmin_mcp/version"
require_relative "activeadmin_mcp/configuration"
require_relative "activeadmin_mcp/authorization"
require_relative "activeadmin_mcp/user_requirements"
require_relative "activeadmin_mcp/protected_resource"
require_relative "activeadmin_mcp/authenticator"
require_relative "activeadmin_mcp/active_admin_ext"
require_relative "activeadmin_mcp/action_definition"
require_relative "activeadmin_mcp/action_schema"
require_relative "activeadmin_mcp/action_params"
require_relative "activeadmin_mcp/action_catalog"
require_relative "activeadmin_mcp/controller_dispatcher"
require_relative "activeadmin_mcp/action_runner"
require_relative "activeadmin_mcp/resource_registry"
require_relative "activeadmin_mcp/form_field_collector"
require_relative "activeadmin_mcp/form_description"
require_relative "activeadmin_mcp/record_writer"
require_relative "activeadmin_mcp/request_handler"
require_relative "activeadmin_mcp/engine"

module ActiveadminMcp
  class Error < StandardError; end

  # Rack names every env key it builds from an HTTP header HTTP_*, so no client
  # can send a header that sets this one.
  DISPATCH_ENV_KEY = "activeadmin_mcp.dispatch"

  class << self
    # True only for a request this gem synthesised to run an ActiveAdmin
    # action on behalf of an MCP client, so host code — a before_action, a
    # resource_params override — can treat MCP writes differently from the
    # admin UI.
    def dispatched?(request)
      return false if request.nil?

      request.get_header(DISPATCH_ENV_KEY) == true
    end

    def config
      @config ||= Configuration.new
    end

    def configure
      yield config
      config.validate!
    end
  end
end
