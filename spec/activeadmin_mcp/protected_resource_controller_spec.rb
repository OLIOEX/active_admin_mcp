require "spec_helper"
require_relative "../../app/controllers/activeadmin_mcp/protected_resource_controller"

RSpec.describe ActiveadminMcp::ProtectedResourceController do
  def get_metadata(script_name = "/mcp")
    env = Rack::MockRequest.env_for(
      "https://admin.example.com#{script_name}/.well-known/oauth-protected-resource",
      "SCRIPT_NAME" => script_name, "PATH_INFO" => "/.well-known/oauth-protected-resource"
    )
    status, headers, body = described_class.action(:show).call(env)
    [status, headers, body.each.to_a.join]
  end

  context "when Doorkeeper authentication is enabled" do
    before do
      ActiveadminMcp.config.authentication_methods = %i[devise_token doorkeeper]
      ActiveadminMcp.config.doorkeeper_scopes = %w[admin_mcp]
      ActiveadminMcp.config.authorization_servers = -> { ["https://auth.example.com"] }
    end

    it "describes the resource at the mount path with the resolved authorisation servers and scopes" do
      status, _headers, body = get_metadata

      expect(status).to eq(200)
      expect(JSON.parse(body)).to eq(
        "resource" => "https://admin.example.com/mcp",
        "authorization_servers" => ["https://auth.example.com"],
        "scopes_supported" => ["admin_mcp"],
        "bearer_methods_supported" => ["header"]
      )
    end

    it "names the resource by the mount point the request arrived through, not the configured mount path" do
      _status, _headers, body = get_metadata("/admin/mcp")

      expect(JSON.parse(body)["resource"]).to eq("https://admin.example.com/admin/mcp")
    end
  end

  context "when Doorkeeper authentication is not enabled" do
    it "is not found, even with static API tokens enabled" do
      ActiveadminMcp.config.authentication_methods = %i[devise_token]

      status, = get_metadata

      expect(status).to eq(404)
    end
  end
end
