module ActiveadminMcp
  class Authenticator
    Result = Data.define(:user, :error, :api_token) do
      def self.authenticated(user, api_token: nil) = new(user: user, error: nil, api_token: api_token)

      def self.refused(error) = new(user: nil, error: error, api_token: nil)
    end

    REFUSALS_BY_PRECEDENCE = %i[missing invalid_token insufficient_scope].freeze
    CHALLENGE_ERRORS = %i[invalid_token insufficient_scope].freeze
    DOORKEEPER_HEADER_NAME = "Authorization".freeze
    BEARER_PREFIX = "Bearer ".freeze
    PROTECTED_RESOURCE_METADATA_PATH = "/.well-known/oauth-protected-resource".freeze

    def initialize(request)
      @request = request
    end

    def call
      refusals = config.authentication_methods.map do |method|
        result = authenticate_with(method)
        return result if result.user

        result.error
      end

      Result.refused(refusals.max_by { REFUSALS_BY_PRECEDENCE.index(it) } || :missing)
    end

    def challenge(error)
      return unless config.doorkeeper_enabled?

      parameters = [%(resource_metadata="#{resource_metadata_url}"), %(scope="#{config.doorkeeper_scopes.join(' ')}")]
      parameters << %(error="#{error}") if CHALLENGE_ERRORS.include?(error)
      "Bearer #{parameters.join(', ')}"
    end

    private

    attr_reader :request

    def config
      ActiveadminMcp.config
    end

    def authenticate_with(method)
      case method
      when :devise_token then authenticate_api_token
      when :doorkeeper then authenticate_doorkeeper_access_token
      end
    end

    def authenticate_api_token
      raw_token = bearer_token(config.auth_header_name)
      return Result.refused(:missing) unless raw_token

      api_token = ApiToken.find_by_raw_token(raw_token)
      return Result.refused(:invalid_token) unless api_token && UserRequirements.met?(api_token.user)

      Result.authenticated(api_token.user, api_token: api_token)
    end

    def authenticate_doorkeeper_access_token
      raw_token = bearer_token(DOORKEEPER_HEADER_NAME)
      return Result.refused(:missing) unless raw_token

      access_token = ::Doorkeeper::AccessToken.by_token(raw_token)
      return Result.refused(:invalid_token) unless access_token&.accessible? && config.doorkeeper_scopes.present?

      user = resource_owner(access_token)
      return Result.refused(:invalid_token) unless UserRequirements.met?(user)
      return Result.refused(:insufficient_scope) unless required_scopes_granted?(access_token)

      Result.authenticated(user)
    end

    def resource_owner(access_token)
      user_model = config.user_class.constantize
      return unless resource_owner_type_matches?(access_token, user_model)

      user_model.find_by(id: access_token.resource_owner_id)
    end

    def resource_owner_type_matches?(access_token, user_model)
      return true unless access_token.has_attribute?(:resource_owner_type)

      access_token.resource_owner_type.nil? || access_token.resource_owner_type == user_model.polymorphic_name
    end

    def required_scopes_granted?(access_token)
      (config.doorkeeper_scopes.map(&:to_s) - access_token.scopes.to_a).empty?
    end

    def bearer_token(header_name)
      header = request.headers[header_name]
      return unless header&.start_with?(BEARER_PREFIX)

      header.delete_prefix(BEARER_PREFIX)
    end

    def resource_metadata_url
      "#{request.base_url}#{config.mount_path.to_s.sub(%r{/+\z}, '')}#{PROTECTED_RESOURCE_METADATA_PATH}"
    end
  end
end
