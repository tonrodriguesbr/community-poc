class AddIntroductionToIdentityUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :identity_users, bulk: true do |t|
      t.string :headline, limit: 60
      t.string :current_work, limit: 140
    end
  end
end
