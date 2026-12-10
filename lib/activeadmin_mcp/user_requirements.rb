module ActiveadminMcp
  module UserRequirements
    module_function

    def met?(user)
      return false if user.nil?

      required_attributes_met?(user) && email_domain_allowed?(user)
    end

    def required_attributes_met?(user)
      ActiveadminMcp.config.required_user_attributes.all? do |attribute, expected|
        user.respond_to?(attribute) && user.public_send(attribute) == expected
      end
    end

    def email_domain_allowed?(user)
      domains = ActiveadminMcp.config.allowed_email_domains.map { |domain| domain.to_s.downcase }
      return true if domains.empty?

      email_attribute = ActiveadminMcp.config.email_attribute
      return false unless user.respond_to?(email_attribute)

      email = user.public_send(email_attribute)
      return false unless email.is_a?(String) && email.include?("@")

      domains.include?(email.split("@").last.downcase)
    end

    private_class_method :required_attributes_met?, :email_domain_allowed?
  end
end
