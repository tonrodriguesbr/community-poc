class AddWeeklyTimeToIdentityUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :identity_users, :weekly_time, :string
    add_check_constraint :identity_users, "weekly_time IN ('under_1h', 'from_1h_to_3h', 'over_3h')",
      name: "identity_users_weekly_time_known"
  end
end
