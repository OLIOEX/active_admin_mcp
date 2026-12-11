require "spec_helper"
require "support/doorkeeper"
require_relative "../../app/controllers/activeadmin_mcp/mcp_controller"

RSpec.describe ActiveadminMcp::McpController do
  let(:user) { User.create!(email: "admin@example.com") }
  let(:ping) { { jsonrpc: "2.0", id: 1, method: "ping" }.to_json }
  let(:unauthorised_body) { { "jsonrpc" => "2.0", "id" => nil, "error" => { "code" => -32_000, "message" => "Unauthorized" } } }
  let(:resource_metadata) { "https://admin.example.com/mcp/.well-known/oauth-protected-resource" }

  def post_mcp(headers = {})
    env = Rack::MockRequest.env_for(
      "https://admin.example.com/mcp/", { method: "POST", input: ping, "CONTENT_TYPE" => "application/json",
                                          "SCRIPT_NAME" => "/mcp", "PATH_INFO" => "/" }.merge(headers)
    )
    status, response_headers, body = described_class.action(:call).call(env)
    [status, response_headers, JSON.parse(body.each.to_a.join)]
  end

  after do
    Doorkeeper::AccessToken.delete_all
    Doorkeeper::Application.delete_all
    ActiveadminMcp::ApiToken.delete_all
    User.delete_all
  end

  context "when only static API tokens are enabled, as in releases before OAuth support" do
    before { ActiveadminMcp.config.authentication_method = :devise_token }

    it "refuses a request without a token with 401, the same JSON-RPC error body and no challenge header" do
      status, headers, body = post_mcp

      expect(status).to eq(401)
      expect(headers).not_to have_key("www-authenticate")
      expect(body).to eq(unauthorised_body)
    end

    it "serves a request carrying a valid static API token" do
      api_token = ActiveadminMcp::ApiToken.create!(user: user)

      status, _headers, body = post_mcp("HTTP_AUTHORIZATION" => "Bearer #{api_token.raw_token}")

      expect(status).to eq(200)
      expect(body).to include("id" => 1, "result" => {})
    end
  end

  context "when Doorkeeper access tokens are enabled" do
    let(:oauth_application) do
      Doorkeeper::Application.create!(name: "MCP client", redirect_uri: "https://client.example.com/callback")
    end

    before do
      ActiveadminMcp.config.authentication_methods = %i[devise_token doorkeeper]
      ActiveadminMcp.config.doorkeeper_scopes = %w[admin_mcp]
    end

    it "refuses a request without a token with 401 and a challenge naming the metadata and scope" do
      status, headers, body = post_mcp

      expect(status).to eq(401)
      expect(headers["www-authenticate"]).to eq(%(Bearer resource_metadata="#{resource_metadata}", scope="admin_mcp"))
      expect(body).to eq(unauthorised_body)
    end

    it "refuses an access token lacking the required scope with 403 and an insufficient_scope challenge" do
      token = Doorkeeper::AccessToken.create!(
        application: oauth_application, resource_owner_id: user.id, scopes: "mcp", expires_in: 3600
      )

      status, headers, body = post_mcp("HTTP_AUTHORIZATION" => "Bearer #{token.token}")

      expect(status).to eq(403)
      expect(headers["www-authenticate"])
        .to eq(%(Bearer resource_metadata="#{resource_metadata}", scope="admin_mcp", error="insufficient_scope"))
      expect(body).to eq(unauthorised_body)
    end
  end
end
