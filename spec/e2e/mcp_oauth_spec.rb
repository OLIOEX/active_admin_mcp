RSpec.describe "OAuth access tokens issued by the host application's Doorkeeper authorisation server" do
  let(:server) { E2E::AppServer.instance }
  let(:resource_metadata_url) { "#{server.base_url}/mcp/.well-known/oauth-protected-resource" }

  before(:context) do
    @admin_access_token = E2E::AppServer.mint_access_token!(email: E2E::AppBuilder::ADMIN_EMAIL, scopes: "admin_mcp")
    @read_only_access_token = E2E::AppServer.mint_access_token!(email: E2E::AppBuilder::ADMIN_EMAIL, scopes: "read_only")
    @outsider_access_token = E2E::AppServer.mint_access_token!(email: E2E::AppBuilder::OUTSIDER_EMAIL, scopes: "admin_mcp")
    @outsider_api_token = E2E::AppServer.mint_token!(email: E2E::AppBuilder::OUTSIDER_EMAIL)
    @mcp_disabled_access_token =
      E2E::AppServer.mint_access_token!(email: E2E::AppBuilder::MCP_DISABLED_EMAIL, scopes: "admin_mcp")
    @mcp_disabled_api_token = E2E::AppServer.mint_token!(email: E2E::AppBuilder::MCP_DISABLED_EMAIL)
  end

  def client_with(token)
    E2E::McpClient.new(url: server.mcp_url, token: token)
  end

  def json_rpc_error_code(response)
    JSON.parse(response.body).dig("error", "code")
  end

  describe "a request carrying an access token" do
    it "lists the tools when the token grants the configured scope to an admin user in an allowed email domain" do
      names = client_with(@admin_access_token).tools_list["tools"].map { |tool| tool["name"] }

      expect(names).to include("list_resources", "query", "update")
    end

    it "runs a tool call, not only the listing, when the token grants the configured scope to an allowed admin user" do
      result = client_with(@admin_access_token).call_tool("query", resource: "Post", q: { slug_eq: "small-gods" })

      expect(result["records"].map { |record| record["title"] }).to eq(["Small Gods"])
    end

    it "is refused with 403 and an insufficient_scope challenge when the token lacks the configured scope" do
      response = client_with(@read_only_access_token).post("tools/list")

      expect(response.code).to eq("403")
      expect(response["WWW-Authenticate"]).to eq(
        %(Bearer resource_metadata="#{resource_metadata_url}", scope="admin_mcp", error="insufficient_scope")
      )
      expect(json_rpc_error_code(response)).to eq(-32_000)
    end

    it "is refused with 401 and an invalid_token challenge when the token's user is outside the allowed email domains" do
      response = client_with(@outsider_access_token).post("tools/list")

      expect(response.code).to eq("401")
      expect(response["WWW-Authenticate"]).to eq(
        %(Bearer resource_metadata="#{resource_metadata_url}", scope="admin_mcp", error="invalid_token")
      )
    end

    it "is refused with 401 and an invalid_token challenge when the token's user lacks a required user attribute value" do
      response = client_with(@mcp_disabled_access_token).post("tools/list")

      expect(response.code).to eq("401")
      expect(response["WWW-Authenticate"]).to eq(
        %(Bearer resource_metadata="#{resource_metadata_url}", scope="admin_mcp", error="invalid_token")
      )
    end

    it "is refused with 401 and an invalid_token challenge when the token was never issued" do
      response = client_with("not-an-issued-access-token").post("tools/list")

      expect(response.code).to eq("401")
      expect(response["WWW-Authenticate"]).to eq(
        %(Bearer resource_metadata="#{resource_metadata_url}", scope="admin_mcp", error="invalid_token")
      )
    end
  end

  describe "a request carrying no token" do
    it "is refused with 401 and a challenge pointing the client at the protected resource metadata and naming the required scope" do
      response = client_with(nil).post("tools/list")

      expect(response.code).to eq("401")
      expect(response["WWW-Authenticate"]).to eq(
        %(Bearer resource_metadata="#{resource_metadata_url}", scope="admin_mcp")
      )
      expect(json_rpc_error_code(response)).to eq(-32_000)
    end
  end

  describe "static API tokens alongside OAuth" do
    it "keeps accepting a static API token minted on the MCP Tokens page when Doorkeeper is also enabled" do
      names = client_with(E2E.token).tools_list["tools"].map { |tool| tool["name"] }

      expect(names).to include("list_resources", "query")
    end

    it "refuses a static API token whose user is outside the allowed email domains, since user requirements apply to every authentication method" do
      response = client_with(@outsider_api_token).post("tools/list")

      expect(response.code).to eq("401")
      expect(json_rpc_error_code(response)).to eq(-32_000)
    end
  end

  describe "static API tokens and required user attributes" do
    it "refuses a static API token whose user lacks a required user attribute value, since user requirements apply to every authentication method" do
      response = client_with(@mcp_disabled_api_token).post("tools/list")

      expect(response.code).to eq("401")
      expect(json_rpc_error_code(response)).to eq(-32_000)
    end
  end

  describe "the protected resource metadata under the mount path" do
    it "is served without authentication, naming this server as the resource, the configured authorisation servers and scopes, and header-only bearer tokens" do
      response = Net::HTTP.get_response(URI(resource_metadata_url))

      expect(response.code).to eq("200")
      expect(JSON.parse(response.body)).to eq(
        "resource" => "#{server.base_url}/mcp",
        "authorization_servers" => ["https://auth.example.com"],
        "scopes_supported" => ["admin_mcp"],
        "bearer_methods_supported" => ["header"]
      )
    end
  end
end
