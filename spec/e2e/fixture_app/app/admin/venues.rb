# Declared with `resource_params` overridden to permit! every submitted
# attribute, as some applications do for a whole namespace, so ActiveAdmin no
# longer filters a write through `permit_params` at all. `verified` is outside
# `permit_params`, so it is what that widening would let through.
ActiveAdmin.register Venue do
  permit_params :name, :secret_note

  controller do
    def resource_params
      [(params[resource_request_name] || params[resource_instance_name]).try(:permit!) || {}]
    end
  end
end
