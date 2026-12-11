module ActiveadminMcp
  module ProtectedResource
    METADATA_PATH = "/.well-known/oauth-protected-resource".freeze

    module_function

    def resource_url(request)
      "#{request.base_url}#{request.script_name}"
    end

    def metadata_url(request)
      "#{resource_url(request)}#{METADATA_PATH}"
    end
  end
end
