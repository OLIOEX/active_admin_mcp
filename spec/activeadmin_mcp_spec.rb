require "spec_helper"

RSpec.describe ActiveadminMcp do
  describe ".config" do
    it "returns a Configuration instance" do
      expect(described_class.config).to be_a(ActiveadminMcp::Configuration)
    end

    it "memoizes the same instance across calls" do
      expect(described_class.config).to be(described_class.config)
    end
  end

  describe ".configure" do
    it "yields the configuration object" do
      expect { |b| described_class.configure(&b) }
        .to yield_with_args(described_class.config)
    end

    it "persists changes made in the block" do
      described_class.configure { |c| c.mount_path = "/custom" }
      expect(described_class.config.mount_path).to eq("/custom")
    end
  end

  describe ".dispatched?" do
    it "is false when there is no request" do
      expect(described_class.dispatched?(nil)).to be(false)
    end

    it "is false for a request that arrived over HTTP" do
      request = ActionDispatch::Request.new(Rack::MockRequest.env_for("/admin/venues/1", method: "PATCH"))

      expect(described_class.dispatched?(request)).to be(false)
    end

    # Rack turns every HTTP header into an env key prefixed HTTP_, so no header
    # a client sends can set the key the gem marks its own requests with.
    it "is false for a request whose client sent a header named like the dispatch marker" do
      env = Rack::MockRequest.env_for(
        "/admin/venues/1",
        method: "PATCH",
        "HTTP_ACTIVEADMIN_MCP_DISPATCH" => "true",
        "HTTP_ACTIVEADMIN_MCP.DISPATCH" => "true"
      )

      expect(described_class.dispatched?(ActionDispatch::Request.new(env))).to be(false)
    end

    it "is false for a request whose dispatch marker is anything other than true itself" do
      env = Rack::MockRequest.env_for("/admin/venues/1", method: "PATCH", "activeadmin_mcp.dispatch" => "true")

      expect(described_class.dispatched?(ActionDispatch::Request.new(env))).to be(false)
    end
  end
end
