class CreateFailureLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :failure_logs do |t|
      t.references :user, null: false, foreign_key: true
      t.references :post, null: true, foreign_key: true
      t.references :post_publication, null: true, foreign_key: true
      t.string :area, null: false
      t.text :message, null: false
      t.json :metadata, null: false, default: {}
      t.datetime :occurred_at, null: false

      t.timestamps
    end

    add_index :failure_logs, [ :user_id, :area, :occurred_at ]
  end
end
