class CreateIdentitySessions < ActiveRecord::Migration[8.1]
  def change
    create_table :identity_sessions do |t|
      t.references :user, null: false, foreign_key: { to_table: :identity_users }

      t.timestamps
    end
  end
end
