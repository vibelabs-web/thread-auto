class CreatePostPublications < ActiveRecord::Migration[8.1]
  def change
    create_table :post_publications do |t|
      t.references :post, null: false, foreign_key: true
      t.references :social_account, null: false, foreign_key: true
      t.string :platform, null: false
      t.string :status, null: false, default: "scheduled"
      t.string :remote_post_id
      t.datetime :published_at
      t.datetime :scheduled_for
      t.string :error_code
      t.text :error_message
      t.datetime :locked_at

      t.timestamps
    end

    add_index :post_publications, [ :post_id, :platform ], unique: true
    add_index :post_publications, [ :status, :scheduled_for ]
    add_index :post_publications, :remote_post_id
  end
end
