class CreatePosts < ActiveRecord::Migration[8.1]
  def change
    create_table :posts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, null: false
      t.text :body
      t.text :instagram_caption
      t.string :image_url
      t.string :status, null: false, default: "draft"
      t.datetime :scheduled_at
      t.datetime :published_at
      t.text :last_error

      t.timestamps
    end

    add_index :posts, [ :user_id, :status, :scheduled_at ]
  end
end
