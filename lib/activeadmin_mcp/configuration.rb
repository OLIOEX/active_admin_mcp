module ActiveadminMcp
  class Configuration
    MOUNT_STRATEGIES = %i[prepend append none].freeze

    AUTHENTICATION_METHODS = %i[devise_token doorkeeper].freeze

    attr_accessor :user_class, :current_user_method, :menu_parent, :mount_path,
                  :auth_header_name, :authorization_servers, :required_user_attributes, :email_attribute

    attr_reader :mount_strategy, :authentication_methods, :doorkeeper_scopes, :allowed_email_domains

    def initialize
      @authentication_methods = [].freeze
      @user_class = "User"
      @current_user_method = :current_admin_user
      @menu_parent = nil
      @mount_path = "/mcp"
      @mount_strategy = :prepend
      @auth_header_name = "Authorization"
      @doorkeeper_scopes = []
      @authorization_servers = []
      @required_user_attributes = {}
      @allowed_email_domains = []
      @email_attribute = :email
    end

    def authentication_methods=(methods)
      methods = Array(methods)
      invalid_methods = methods - AUTHENTICATION_METHODS
      unless invalid_methods.empty?
        raise ArgumentError,
              "Invalid authentication method: #{invalid_methods.join(', ')}. " \
              "Must be one of: #{AUTHENTICATION_METHODS.join(', ')}"
      end

      @authentication_methods = methods.dup.freeze
    end

    def doorkeeper_scopes=(scopes)
      raise ArgumentError, "doorkeeper_scopes must not be nil: name the scopes an access token must carry" if scopes.nil?

      @doorkeeper_scopes = Array(scopes).map(&:to_s)
    end

    def allowed_email_domains=(domains)
      raise ArgumentError, "allowed_email_domains must not be nil: use [] explicitly to allow any domain" if domains.nil?

      @allowed_email_domains = Array(domains).map(&:to_s)
    end

    def authentication_method=(method)
      self.authentication_methods = Array(method)
    end

    def authentication_method
      authentication_methods.first
    end

    def doorkeeper_enabled?
      authentication_methods.include?(:doorkeeper)
    end

    def api_tokens_enabled?
      authentication_methods.include?(:devise_token)
    end

    def resolved_authorization_servers
      servers = authorization_servers
      Array(servers.respond_to?(:call) ? servers.call : servers)
    end

    def validate!
      return unless doorkeeper_enabled?

      raise Error, "authentication_methods includes :doorkeeper but Doorkeeper is not loaded" unless defined?(::Doorkeeper)
      raise Error, "doorkeeper_scopes must not be empty when :doorkeeper authentication is enabled" if doorkeeper_scopes.empty?
    end

    def mount_strategy=(strategy)
      unless MOUNT_STRATEGIES.include?(strategy)
        raise ArgumentError, "Invalid mount strategy: #{strategy}. Must be one of: #{MOUNT_STRATEGIES.join(', ')}"
      end

      @mount_strategy = strategy
    end

    def authentication_enabled?
      authentication_methods.any?
    end
  end
end
