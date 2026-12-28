class AddOnboardingClosedAtToIdentityUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :identity_users, :onboarding_closed_at, :datetime
  end
end
