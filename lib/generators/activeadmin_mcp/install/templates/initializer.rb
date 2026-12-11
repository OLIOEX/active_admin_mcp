ActiveadminMcp.configure do |config|
  # Uncomment to enable API token authentication.
  # Requires running the auth migration first:
  #   rails generate activeadmin_mcp:install --auth
  #
  # config.authentication_method = :devise_token

  # To also accept OAuth access tokens issued by your application's own
  # Doorkeeper authorisation server, list both methods. Static API tokens keep
  # working. See "OAuth with Doorkeeper" in the README for what your
  # authorisation server must provide.
  # config.authentication_methods = %i[devise_token doorkeeper]

  # Scopes a Doorkeeper access token must have been granted, all of them.
  # Required when :doorkeeper is enabled; register them with Doorkeeper too.
  # config.doorkeeper_scopes = %w[admin_mcp]

  # Issuer URLs of your authorisation server, advertised in the protected
  # resource metadata at <mount_path>/.well-known/oauth-protected-resource.
  # May be a callable, which is called on every metadata request.
  # config.authorization_servers = ["https://admin.example.com"]

  # Who may use the MCP server at all, whichever way they authenticate,
  # checked on every request.
  # config.allowed_email_domains = %w[example.com]
  # config.required_user_attributes = { mcp_enabled: true }
  # config.email_attribute = :email

  # The Devise model class used for authentication.
  # config.user_class = "User"

  # The controller method that returns the current user.
  # config.current_user_method = :current_admin_user

  # Parent menu for the MCP Tokens page in ActiveAdmin.
  # config.menu_parent = "Settings"

  # Path where the MCP server is mounted.
  # config.mount_path = "/mcp"

  # How the engine adds its route: :prepend (default), :append, or :none.
  # Set it to :none when you want to mount the engine yourself, for instance
  # inside a constraints block your admin routes already sit in.
  # config.mount_strategy = :prepend

  # HTTP header used to read the Bearer token from.
  # Useful when a reverse proxy (e.g. AWS Verified Access) strips the
  # standard Authorization header.
  # config.auth_header_name = "Authorization"
end
