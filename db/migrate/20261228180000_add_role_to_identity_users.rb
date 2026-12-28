class AddRoleToIdentityUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :identity_users, :role, :string, null: false, default: "member"
    add_check_constraint :identity_users, "role IN ('member', 'admin')", name: "identity_users_role_known"
  end
end
