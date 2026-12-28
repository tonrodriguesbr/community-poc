class CreateIdentityInterests < ActiveRecord::Migration[8.1]
  def change
    create_table :identity_interests do |t|
      t.references :user, null: false, index: false, foreign_key: { to_table: :identity_users }
      t.string :topic, null: false
      t.string :kind, null: false

      t.timestamps
      t.index %i[ user_id topic kind ], unique: true

      t.check_constraint "kind IN ('learn', 'help')", name: "identity_interests_kind_known"
    end
  end
end
