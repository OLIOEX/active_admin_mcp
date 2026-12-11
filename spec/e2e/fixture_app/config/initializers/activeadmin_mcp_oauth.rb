ActiveadminMcp.configure do |config|
  config.authentication_methods = %i[devise_token doorkeeper]
  config.doorkeeper_scopes = %w[admin_mcp]
  config.authorization_servers = -> { ["https://auth.example.com"] }
  config.allowed_email_domains = %w[example.com]
  config.required_user_attributes = { mcp_enabled: true }
end
