module ActiveadminMcp
  class ProtectedResourceController < ActionController::API
    BEARER_METHODS_SUPPORTED = %w[header].freeze

    def show
      config = ActiveadminMcp.config
      return head(:not_found) unless config.doorkeeper_enabled?

      render json: {
        resource: ProtectedResource.resource_url(request),
        authorization_servers: config.resolved_authorization_servers,
        scopes_supported: config.doorkeeper_scopes,
        bearer_methods_supported: BEARER_METHODS_SUPPORTED,
      }
    end
  end
end
