class CreateIdentityUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :identity_users do |t|
      t.string :name, null: false
      t.string :email, null: false, index: { unique: true }
      t.string :password_digest, null: false

      t.timestamps
    end
  end
end
