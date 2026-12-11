require "spec_helper"
require "support/doorkeeper"

RSpec.describe ActiveadminMcp::Authenticator do
  let(:user) { User.create!(email: "admin@example.com") }
  let(:oauth_application) do
    Doorkeeper::Application.create!(name: "MCP client", redirect_uri: "https://client.example.com/callback")
  end
  let(:headers) { {} }
  let(:script_name) { "/mcp" }
  let(:request) do
    ActionDispatch::Request.new(
      Rack::MockRequest.env_for(
        "https://admin.example.com/mcp/", { "SCRIPT_NAME" => script_name, "PATH_INFO" => "/" }.merge(headers)
      )
    )
  end

  def create_access_token(scopes: "admin_mcp", resource_owner_id: user.id, **attributes)
    Doorkeeper::AccessToken.create!(
      application: oauth_application, resource_owner_id: resource_owner_id, scopes: scopes, expires_in: 3600,
      **attributes
    )
  end

  def authenticate
    described_class.new(request).call
  end

  before do
    ActiveadminMcp.config.doorkeeper_scopes = %w[admin_mcp]
  end

  after do
    Doorkeeper::AccessToken.delete_all
    Doorkeeper::Application.delete_all
    ActiveadminMcp::ApiToken.delete_all
    User.delete_all
  end

  context "when only Doorkeeper authentication is enabled" do
    before { ActiveadminMcp.config.authentication_methods = %i[doorkeeper] }

    it "authenticates the resource owner of an accessible token carrying the configured scope" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token.token}"

      result = authenticate

      expect(result.user).to eq(user)
      expect(result.error).to be_nil
      expect(result.api_token).to be_nil
    end

    it "authenticates a token carrying the configured scope among others" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token(scopes: 'mcp admin_mcp').token}"

      expect(authenticate.user).to eq(user)
    end

    it "refuses an expired token as invalid" do
      token = create_access_token(created_at: 2.hours.ago, expires_in: 3600)
      headers["HTTP_AUTHORIZATION"] = "Bearer #{token.token}"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token)
    end

    it "refuses a revoked token as invalid" do
      token = create_access_token(revoked_at: 1.minute.ago)
      headers["HTTP_AUTHORIZATION"] = "Bearer #{token.token}"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token)
    end

    it "refuses an unknown token as invalid" do
      headers["HTTP_AUTHORIZATION"] = "Bearer not-a-real-token"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token)
    end

    it "refuses a token issued without a resource owner as invalid" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token(resource_owner_id: nil).token}"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token)
    end

    it "refuses a token whose resource owner is a different model as invalid" do
      token = create_access_token(resource_owner_type: "Volunteer")
      headers["HTTP_AUTHORIZATION"] = "Bearer #{token.token}"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token)
    end

    it "authenticates a token whose resource owner type is the configured user class" do
      token = create_access_token(resource_owner_type: "User")
      headers["HTTP_AUTHORIZATION"] = "Bearer #{token.token}"

      expect(authenticate.user).to eq(user)
    end

    it "refuses a token carrying a different scope as insufficient" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token(scopes: 'mcp').token}"

      expect(authenticate).to have_attributes(user: nil, error: :insufficient_scope)
    end

    it "refuses a token whose scope only starts with the configured scope as insufficient" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token(scopes: 'admin_mcp_extra').token}"

      expect(authenticate).to have_attributes(user: nil, error: :insufficient_scope)
    end

    it "refuses a token carrying only some of several configured scopes as insufficient" do
      ActiveadminMcp.config.doorkeeper_scopes = %w[admin_mcp admin_write]
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token(scopes: 'admin_mcp').token}"

      expect(authenticate).to have_attributes(user: nil, error: :insufficient_scope)
    end

    it "refuses every token as invalid when no Doorkeeper scopes are configured" do
      ActiveadminMcp.config.doorkeeper_scopes = []
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token(scopes: 'admin_mcp').token}"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token)
    end

    it "refuses as invalid a token whose resource owner fails the required user attributes" do
      ActiveadminMcp.config.required_user_attributes = { email: "someone-else@example.com" }
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token.token}"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token)
    end

    it "reports missing credentials when no Authorization header is sent" do
      expect(authenticate).to have_attributes(user: nil, error: :missing)
    end

    it "accepts the bearer scheme in any letter case" do
      headers["HTTP_AUTHORIZATION"] = "bearer #{create_access_token.token}"

      expect(authenticate.user).to eq(user)
    end

    it "reports missing credentials when the Authorization header is not a bearer token" do
      headers["HTTP_AUTHORIZATION"] = "Basic dXNlcjpwYXNz"

      expect(authenticate).to have_attributes(user: nil, error: :missing)
    end
  end

  context "when static API tokens and Doorkeeper are both enabled" do
    let(:api_token) { ActiveadminMcp::ApiToken.create!(user: user) }

    before do
      ActiveadminMcp.config.authentication_methods = %i[devise_token doorkeeper]
      ActiveadminMcp.config.auth_header_name = "X-MCP-Authorization"
    end

    it "authenticates a static API token sent in the configured header and returns it for touching" do
      headers["HTTP_X_MCP_AUTHORIZATION"] = "Bearer #{api_token.raw_token}"

      result = authenticate

      expect(result.user).to eq(user)
      expect(result.api_token).to eq(api_token)
    end

    it "authenticates an OAuth access token sent in the Authorization header" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token.token}"

      result = authenticate

      expect(result.user).to eq(user)
      expect(result.api_token).to be_nil
    end

    it "refuses a static API token whose user fails the required user attributes without returning it" do
      ActiveadminMcp.config.required_user_attributes = { email: "someone-else@example.com" }
      headers["HTTP_X_MCP_AUTHORIZATION"] = "Bearer #{api_token.raw_token}"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token, api_token: nil)
    end

    it "accepts the bearer scheme in any letter case for a static API token" do
      headers["HTTP_X_MCP_AUTHORIZATION"] = "BEARER #{api_token.raw_token}"

      expect(authenticate.user).to eq(user)
    end

    it "reports missing credentials when the static header is not a bearer token" do
      headers["HTTP_X_MCP_AUTHORIZATION"] = "Basic #{api_token.raw_token}"

      expect(authenticate).to have_attributes(user: nil, error: :missing)
    end

    it "reports insufficient scope when the static header is absent and the OAuth token lacks the scope" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token(scopes: 'mcp').token}"

      expect(authenticate).to have_attributes(user: nil, error: :insufficient_scope)
    end

    it "reports missing credentials when neither header is sent" do
      expect(authenticate).to have_attributes(user: nil, error: :missing)
    end
  end

  context "when static API tokens and Doorkeeper share the Authorization header" do
    before { ActiveadminMcp.config.authentication_methods = %i[devise_token doorkeeper] }

    it "authenticates an OAuth access token that is not a static API token" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token.token}"

      expect(authenticate.user).to eq(user)
    end

    it "reports insufficient scope rather than an invalid token for an OAuth token lacking the scope" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token(scopes: 'mcp').token}"

      expect(authenticate).to have_attributes(user: nil, error: :insufficient_scope)
    end
  end

  context "when only static API tokens are enabled" do
    before { ActiveadminMcp.config.authentication_methods = %i[devise_token] }

    it "does not accept an OAuth access token" do
      headers["HTTP_AUTHORIZATION"] = "Bearer #{create_access_token.token}"

      expect(authenticate).to have_attributes(user: nil, error: :invalid_token)
    end
  end

  describe "#challenge" do
    before { ActiveadminMcp.config.authentication_methods = %i[doorkeeper] }

    let(:resource_metadata) { "https://admin.example.com/mcp/.well-known/oauth-protected-resource" }

    it "points at the protected resource metadata and names the required scopes when credentials are missing" do
      ActiveadminMcp.config.doorkeeper_scopes = %w[admin_mcp admin_write]

      expect(described_class.new(request).challenge(:missing))
        .to eq(%(Bearer resource_metadata="#{resource_metadata}", scope="admin_mcp admin_write"))
    end

    it "adds the invalid_token error for an invalid token" do
      expect(described_class.new(request).challenge(:invalid_token))
        .to eq(%(Bearer resource_metadata="#{resource_metadata}", scope="admin_mcp", error="invalid_token"))
    end

    it "adds the insufficient_scope error for a token lacking the scope" do
      expect(described_class.new(request).challenge(:insufficient_scope))
        .to eq(%(Bearer resource_metadata="#{resource_metadata}", scope="admin_mcp", error="insufficient_scope"))
    end

    context "when the engine is mounted somewhere other than the configured mount path" do
      let(:script_name) { "/admin/mcp" }

      it "points at the metadata under the mount point the request arrived through" do
        expect(described_class.new(request).challenge(:missing))
          .to include(%(resource_metadata="https://admin.example.com/admin/mcp/.well-known/oauth-protected-resource"))
      end
    end

    it "offers no challenge when Doorkeeper authentication is not enabled" do
      ActiveadminMcp.config.authentication_methods = %i[devise_token]

      expect(described_class.new(request).challenge(:missing)).to be_nil
    end
  end
end
