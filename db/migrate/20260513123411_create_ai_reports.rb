class CreateAiReports < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_reports do |t|
      t.references :user, null: false, foreign_key: true
      t.string :report_type, null: false
      t.date :period_start
      t.date :period_end
      t.string :platform
      t.string :title, null: false
      t.text :body
      t.string :status, null: false, default: "generated"
      t.datetime :generated_at

      t.timestamps
    end

    add_index :ai_reports, [ :user_id, :report_type, :period_start, :period_end, :platform ], name: "index_ai_reports_period"
  end
end
