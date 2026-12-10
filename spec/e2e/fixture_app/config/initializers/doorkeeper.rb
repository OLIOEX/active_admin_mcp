Doorkeeper.configure do
  orm :active_record

  default_scopes :admin_mcp
  optional_scopes :read_only

  access_token_expires_in 1.hour
end
