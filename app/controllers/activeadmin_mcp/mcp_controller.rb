module ActiveadminMcp
  class McpController < ActionController::API
    before_action :authenticate_mcp_token!

    attr_reader :current_mcp_user

    def call
      request_body = JSON.parse(request.body.read)
      response = RequestHandler.new(current_user: current_mcp_user).handle(request_body)

      response ? render(json: response) : head(:no_content)
    rescue JSON::ParserError => e
      render json: { jsonrpc: "2.0", error: { code: -32_700, message: e.message } }, status: :bad_request
    end

    private

    def authenticate_mcp_token!
      return unless ActiveadminMcp.config.authentication_enabled?

      authenticator = Authenticator.new(request)
      result = authenticator.call
      return refuse_authentication(authenticator, result.error) unless result.user

      @current_mcp_user = result.user
      result.api_token&.touch_last_used!
    rescue ActiveRecord::StatementInvalid
      render json: jsonrpc_error(-32_000, "Authentication not configured — run migrations"),
             status: :internal_server_error
    end

    def refuse_authentication(authenticator, error)
      challenge = authenticator.challenge(error)
      response.headers["WWW-Authenticate"] = challenge if challenge
      status = error == :insufficient_scope ? :forbidden : :unauthorized
      render json: jsonrpc_error(-32_000, "Unauthorized"), status: status
    end

    def jsonrpc_error(code, message)
      { jsonrpc: "2.0", id: nil, error: { code: code, message: message } }
    end
  end
end
