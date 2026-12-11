# A block-form `permit_params` that narrows by the request it is answering for,
# in the two ways ActiveAdmin's own documentation and this gem invite: `code`
# only on create, read from `params[:action]`, and `secret_note` never from an
# MCP write, read from `ActiveadminMcp.dispatched?`. `resource_params` is
# widened to permit! everything, so the block's answer is the only filter a
# write goes through.
ActiveAdmin.register Booking do
  permit_params do
    permitted = [:name]
    permitted << :code if params[:action] == "create"
    permitted << :secret_note unless ActiveadminMcp.dispatched?(request)
    permitted
  end

  controller do
    def resource_params
      [(params[resource_request_name] || params[resource_instance_name]).try(:permit!) || {}]
    end
  end
end
