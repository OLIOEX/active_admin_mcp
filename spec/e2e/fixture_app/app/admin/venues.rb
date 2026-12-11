# Declared in the two shapes a host application uses to treat writes
# differently from what `permit_params` alone says:
#
#   * `resource_params` overridden to permit! every submitted attribute, as some
#     applications do for a whole namespace, so ActiveAdmin no longer filters a
#     write through `permit_params` at all. `verified` is outside
#     `permit_params`, so it is what that widening would let through.
#   * a `before_action` that withholds `secret_note` from writes made through
#     the MCP server, recognised with `ActiveadminMcp.dispatched?`, while the
#     admin UI may still write it.
ActiveAdmin.register Venue do
  permit_params :name, :secret_note

  controller do
    before_action :withhold_secret_note_from_mcp, only: %i[create update]

    def resource_params
      [(params[resource_request_name] || params[resource_instance_name]).try(:permit!) || {}]
    end

    private

    def withhold_secret_note_from_mcp
      params[:venue]&.delete(:secret_note) if ActiveadminMcp.dispatched?(request)
    end
  end
end
