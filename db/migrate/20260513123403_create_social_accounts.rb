class CreateSocialAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :social_accounts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :provider, null: false, default: "meta"
      t.string :platform, null: false
      t.string :account_name
      t.string :remote_account_id
      t.text :access_token_ciphertext
      t.text :refresh_token_ciphertext
      t.datetime :token_expires_at
      t.datetime :connected_at
      t.datetime :disconnected_at
      t.string :status, null: false, default: "connected"
      t.text :last_error

      t.timestamps
    end

    add_index :social_accounts, [ :user_id, :platform, :remote_account_id ], unique: true, name: "index_social_accounts_identity"
  end
end
