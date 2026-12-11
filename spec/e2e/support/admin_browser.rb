require "net/http"
require "uri"

module E2E
  # Signs in to the admin UI with Devise and submits its forms the way a
  # browser would, carrying the session cookie and the CSRF token Rails puts on
  # every page, so the suite can make a real admin UI write to compare with
  # the same write made through the MCP server.
  class AdminBrowser
    class RequestFailed < StandardError; end

    def initialize(base_url:, email: AppBuilder::ADMIN_EMAIL, password: AppBuilder::ADMIN_PASSWORD)
      @base_url = base_url
      @email = email
      @password = password
      @cookies = {}
    end

    def sign_in
      response = submit_form(
        "/admin/login",
        {
          "authenticity_token" => csrf_token_on("/admin/login"),
          "admin_user[email]" => @email,
          "admin_user[password]" => @password,
        }
      )

      raise RequestFailed, "Sign-in was refused for #{@email}" if response["Location"].to_s.end_with?("/login")

      self
    end

    def update(path, fields, headers: {})
      form = { "_method" => "patch", "authenticity_token" => csrf_token_on("#{path}/edit") }.merge(fields)
      submit_form(path, form, headers: headers)
    end

    private

    def csrf_token_on(path)
      body = perform(Net::HTTP::Get.new(uri(path))).body
      body[/<meta name="csrf-token" content="([^"]+)"/, 1] ||
        raise(RequestFailed, "No CSRF token on #{path}")
    end

    def submit_form(path, fields, headers: {})
      request = Net::HTTP::Post.new(uri(path))
      request.set_form_data(fields)
      headers.each { |name, value| request[name] = value }
      response = perform(request)

      raise RequestFailed, "POST #{path} returned #{response.code}" unless response.is_a?(Net::HTTPRedirection)

      response
    end

    def perform(request)
      request["Cookie"] = @cookies.map { |name, value| "#{name}=#{value}" }.join("; ") if @cookies.any?
      response = Net::HTTP.start(request.uri.hostname, request.uri.port) { |http| http.request(request) }
      remember_cookies(response)
      response
    end

    def remember_cookies(response)
      Array(response.get_fields("Set-Cookie")).each do |cookie|
        name, value = cookie.split(";", 2).first.split("=", 2)
        @cookies[name] = value
      end
    end

    def uri(path)
      URI.join(@base_url, path)
    end
  end
end
