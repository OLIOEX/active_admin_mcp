require "spec_helper"

RSpec.describe ActiveadminMcp::Configuration do
  subject(:config) { described_class.new }

  describe "defaults" do
    it "uses the expected default values" do
      expect(config.authentication_method).to be_nil
      expect(config.user_class).to eq("User")
      expect(config.current_user_method).to eq(:current_admin_user)
      expect(config.menu_parent).to be_nil
      expect(config.mount_path).to eq("/mcp")
      expect(config.mount_strategy).to eq(:prepend)
      expect(config.auth_header_name).to eq("Authorization")
    end

    it "has no authentication methods and empty OAuth and user requirement settings" do
      expect(config.authentication_methods).to eq([])
      expect(config.doorkeeper_scopes).to eq([])
      expect(config.authorization_servers).to eq([])
      expect(config.required_user_attributes).to eq({})
      expect(config.allowed_email_domains).to eq([])
      expect(config.email_attribute).to eq(:email)
    end
  end

  describe "#authentication_method=" do
    it "sets a single authentication method as the list of methods" do
      config.authentication_method = :devise_token
      expect(config.authentication_methods).to eq([:devise_token])
      expect(config.authentication_method).to eq(:devise_token)
    end

    it "clears the methods when set to nil" do
      config.authentication_method = :devise_token
      config.authentication_method = nil
      expect(config.authentication_methods).to eq([])
      expect(config.authentication_method).to be_nil
    end
  end

  describe "#authentication_methods=" do
    it "accepts devise_token and doorkeeper together" do
      config.authentication_methods = %i[devise_token doorkeeper]
      expect(config.authentication_methods).to eq(%i[devise_token doorkeeper])
      expect(config.authentication_method).to eq(:devise_token)
      expect(config.api_tokens_enabled?).to be(true)
      expect(config.doorkeeper_enabled?).to be(true)
    end

    it "raises ArgumentError for an unsupported method" do
      expect { config.authentication_methods = %i[bogus] }
        .to raise_error(ArgumentError, /Invalid authentication method: bogus.*devise_token, doorkeeper/)
    end
  end

  describe "list settings given a single value or symbols" do
    it "stores doorkeeper_scopes as a list of strings" do
      config.doorkeeper_scopes = :admin_mcp

      expect(config.doorkeeper_scopes).to eq(["admin_mcp"])
    end

    it "stores allowed_email_domains as a list of strings" do
      config.allowed_email_domains = "example.com"

      expect(config.allowed_email_domains).to eq(["example.com"])
    end
  end

  describe "list settings given nil" do
    it "refuses nil doorkeeper_scopes rather than treating it as no scopes" do
      expect { config.doorkeeper_scopes = nil }.to raise_error(ArgumentError, /doorkeeper_scopes/)
    end

    it "refuses nil allowed_email_domains rather than allowing every domain" do
      expect { config.allowed_email_domains = nil }.to raise_error(ArgumentError, /allowed_email_domains.*\[\]/)
    end

    it "allows every domain only when given an explicit empty list" do
      config.allowed_email_domains = []

      expect(config.allowed_email_domains).to eq([])
    end
  end

  describe "authentication methods held by the configuration" do
    it "cannot be extended in place past the allow-list" do
      config.authentication_methods = %i[devise_token]

      expect { config.authentication_methods << :anything }.to raise_error(FrozenError)
      expect(config.authentication_methods).to eq(%i[devise_token])
    end

    it "does not freeze the caller's own list" do
      methods = %i[devise_token]
      config.authentication_methods = methods

      expect(methods).not_to be_frozen
    end
  end

  describe "#resolved_authorization_servers" do
    it "returns an array as given" do
      config.authorization_servers = ["https://auth.example.com"]
      expect(config.resolved_authorization_servers).to eq(["https://auth.example.com"])
    end

    it "calls a callable and returns its value" do
      config.authorization_servers = -> { ["https://auth.example.com"] }
      expect(config.resolved_authorization_servers).to eq(["https://auth.example.com"])
    end
  end

  describe "#validate!" do
    it "passes when no authentication methods are enabled" do
      expect { config.validate! }.not_to raise_error
    end

    it "passes for devise_token alone" do
      config.authentication_method = :devise_token
      expect { config.validate! }.not_to raise_error
    end

    it "raises when doorkeeper is enabled without scopes" do
      stub_const("Doorkeeper", Module.new)
      config.authentication_methods = %i[doorkeeper]
      expect { config.validate! }.to raise_error(ActiveadminMcp::Error, /doorkeeper_scopes/)
    end

    it "raises when doorkeeper is enabled but not loaded" do
      hide_const("Doorkeeper")
      config.authentication_methods = %i[doorkeeper]
      config.doorkeeper_scopes = %w[mcp]
      expect { config.validate! }.to raise_error(ActiveadminMcp::Error, /Doorkeeper/)
    end

    it "passes when doorkeeper is enabled, loaded, and scopes are set" do
      stub_const("Doorkeeper", Module.new)
      config.authentication_methods = %i[doorkeeper]
      config.doorkeeper_scopes = %w[mcp]
      expect { config.validate! }.not_to raise_error
    end
  end

  describe "ActiveadminMcp.configure" do
    around do |example|
      original = ActiveadminMcp.instance_variable_get(:@config)
      ActiveadminMcp.instance_variable_set(:@config, described_class.new)
      example.run
    ensure
      ActiveadminMcp.instance_variable_set(:@config, original)
    end

    it "validates the configuration after yielding" do
      stub_const("Doorkeeper", Module.new)

      expect do
        ActiveadminMcp.configure { |configuration| configuration.authentication_methods = %i[doorkeeper] }
      end.to raise_error(ActiveadminMcp::Error, /doorkeeper_scopes/)
    end
  end

  describe "#mount_strategy=" do
    it "accepts each supported strategy" do
      described_class::MOUNT_STRATEGIES.each do |strategy|
        config.mount_strategy = strategy
        expect(config.mount_strategy).to eq(strategy)
      end
    end

    it "raises ArgumentError for an unsupported strategy" do
      expect { config.mount_strategy = :sideways }
        .to raise_error(ArgumentError, /Invalid mount strategy: sideways/)
    end

    it "lists the valid strategies in the error message" do
      expect { config.mount_strategy = :nope }
        .to raise_error(ArgumentError, /prepend, append, none/)
    end
  end

  describe "#authentication_enabled?" do
    it "is true only when the method is :devise_token" do
      config.authentication_method = :devise_token
      expect(config.authentication_enabled?).to be(true)
    end

    it "is false when no authentication method is set" do
      config.authentication_method = nil
      expect(config.authentication_enabled?).to be(false)
    end

    it "is true when doorkeeper is enabled" do
      config.authentication_methods = %i[doorkeeper]
      expect(config.authentication_enabled?).to be(true)
    end

    it "rejects an unrecognised authentication method" do
      expect { config.authentication_method = :something_else }.to raise_error(ArgumentError)
    end
  end
end
