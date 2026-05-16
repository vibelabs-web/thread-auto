class CreatePostMetrics < ActiveRecord::Migration[8.1]
  def change
    create_table :post_metrics do |t|
      t.references :post_publication, null: false, foreign_key: true
      t.datetime :captured_at, null: false
      t.integer :views
      t.integer :reach
      t.integer :impressions
      t.integer :likes
      t.integer :replies
      t.integer :reposts
      t.integer :quotes
      t.integer :comments
      t.integer :saves
      t.integer :shares
      t.decimal :engagement_rate, precision: 8, scale: 4, null: false, default: 0
      t.json :metadata, null: false, default: {}

      t.timestamps
    end

    add_index :post_metrics, [ :post_publication_id, :captured_at ], unique: true, name: "index_post_metrics_snapshot"
  end
end
