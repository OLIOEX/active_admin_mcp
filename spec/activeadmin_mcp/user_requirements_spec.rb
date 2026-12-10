require "spec_helper"

RSpec.describe ActiveadminMcp::UserRequirements do
  let(:user_class) { Struct.new(:admin, :email, keyword_init: true) }

  around do |example|
    saved = ActiveadminMcp.instance_variable_get(:@config)
    ActiveadminMcp.instance_variable_set(:@config, ActiveadminMcp::Configuration.new)
    example.run
  ensure
    ActiveadminMcp.instance_variable_set(:@config, saved)
  end

  def user(admin: true, email: "a@example.com")
    user_class.new(admin: admin, email: email)
  end

  context "with an empty configuration" do
    it "passes any user" do
      expect(described_class.met?(user)).to be(true)
    end

    it "fails nil" do
      expect(described_class.met?(nil)).to be(false)
    end
  end

  context "with a required attribute" do
    before { ActiveadminMcp.config.required_user_attributes = { admin: true } }

    it "passes when the attribute matches" do
      expect(described_class.met?(user(admin: true))).to be(true)
    end

    it "fails when false or nil" do
      expect(described_class.met?(user(admin: false))).to be(false)
      expect(described_class.met?(user(admin: nil))).to be(false)
    end

    it "fails a truthy value that is not exactly the required one" do
      expect(described_class.met?(user(admin: "yes"))).to be(false)
    end

    it "fails when the user does not respond to the attribute" do
      expect(described_class.met?(Struct.new(:email).new("a@example.com"))).to be(false)
    end
  end

  context "with allowed email domains" do
    before { ActiveadminMcp.config.allowed_email_domains = %w[example.com] }

    it "passes matching domains regardless of case" do
      expect(described_class.met?(user(email: "a@example.com"))).to be(true)
      expect(described_class.met?(user(email: "A@EXAMPLE.COM"))).to be(true)
    end

    it "fails lookalike domains and a nil email" do
      %w[a@example.com.evil.io a@sub.example.com a@evilexample.com].each do |email|
        expect(described_class.met?(user(email: email))).to be(false)
      end
      expect(described_class.met?(user(email: nil))).to be(false)
    end

    it "fails an email with no @ and one with a second @ hiding another domain" do
      expect(described_class.met?(user(email: "example.com"))).to be(false)
      expect(described_class.met?(user(email: "a@example.com@evil.io"))).to be(false)
    end

    it "matches a domain configured in mixed case" do
      ActiveadminMcp.config.allowed_email_domains = %w[Example.COM]

      expect(described_class.met?(user(email: "a@example.com"))).to be(true)
    end

    it "fails when the user does not respond to the email attribute" do
      expect(described_class.met?(Struct.new(:admin).new(true))).to be(false)
    end

    it "uses the configured email attribute" do
      ActiveadminMcp.config.email_attribute = :login
      login_user = Struct.new(:login).new("a@example.com")
      expect(described_class.met?(login_user)).to be(true)
    end
  end
end
