class AddMcpEnabledToAdminUsers < ActiveRecord::Migration[7.2]
  def change
    add_column :admin_users, :mcp_enabled, :boolean, null: false, default: true
  end
end
