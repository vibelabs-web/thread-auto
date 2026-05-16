# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_05_13_163822) do
  create_table "ai_reports", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.datetime "generated_at"
    t.date "period_end"
    t.date "period_start"
    t.string "platform"
    t.string "report_type", null: false
    t.string "status", default: "generated", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["user_id", "report_type", "period_start", "period_end", "platform"], name: "index_ai_reports_period"
    t.index ["user_id"], name: "index_ai_reports_on_user_id"
  end

  create_table "failure_logs", force: :cascade do |t|
    t.string "area", null: false
    t.datetime "created_at", null: false
    t.text "message", null: false
    t.json "metadata", default: {}, null: false
    t.datetime "occurred_at", null: false
    t.integer "post_id"
    t.integer "post_publication_id"
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["post_id"], name: "index_failure_logs_on_post_id"
    t.index ["post_publication_id"], name: "index_failure_logs_on_post_publication_id"
    t.index ["user_id", "area", "occurred_at"], name: "index_failure_logs_on_user_id_and_area_and_occurred_at"
    t.index ["user_id"], name: "index_failure_logs_on_user_id"
  end

  create_table "post_metrics", force: :cascade do |t|
    t.datetime "captured_at", null: false
    t.integer "comments"
    t.datetime "created_at", null: false
    t.decimal "engagement_rate", precision: 8, scale: 4, default: "0.0", null: false
    t.integer "impressions"
    t.integer "likes"
    t.json "metadata", default: {}, null: false
    t.integer "post_publication_id", null: false
    t.integer "quotes"
    t.integer "reach"
    t.integer "replies"
    t.integer "reposts"
    t.integer "saves"
    t.integer "shares"
    t.datetime "updated_at", null: false
    t.integer "views"
    t.index ["post_publication_id", "captured_at"], name: "index_post_metrics_snapshot", unique: true
    t.index ["post_publication_id"], name: "index_post_metrics_on_post_publication_id"
  end

  create_table "post_publications", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "error_code"
    t.text "error_message"
    t.datetime "locked_at"
    t.string "platform", null: false
    t.integer "post_id", null: false
    t.datetime "published_at"
    t.string "remote_post_id"
    t.datetime "scheduled_for"
    t.integer "social_account_id", null: false
    t.string "status", default: "scheduled", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id", "platform"], name: "index_post_publications_on_post_id_and_platform", unique: true
    t.index ["post_id"], name: "index_post_publications_on_post_id"
    t.index ["remote_post_id"], name: "index_post_publications_on_remote_post_id"
    t.index ["social_account_id"], name: "index_post_publications_on_social_account_id"
    t.index ["status", "scheduled_for"], name: "index_post_publications_on_status_and_scheduled_for"
  end

  create_table "posts", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.string "image_url"
    t.text "instagram_caption"
    t.text "last_error"
    t.datetime "published_at"
    t.datetime "scheduled_at"
    t.string "status", default: "draft", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["user_id", "status", "scheduled_at"], name: "index_posts_on_user_id_and_status_and_scheduled_at"
    t.index ["user_id"], name: "index_posts_on_user_id"
  end

  create_table "social_accounts", force: :cascade do |t|
    t.text "access_token"
    t.string "account_name"
    t.datetime "connected_at"
    t.datetime "created_at", null: false
    t.datetime "disconnected_at"
    t.text "last_error"
    t.string "platform", null: false
    t.string "provider", default: "meta", null: false
    t.text "refresh_token"
    t.string "remote_account_id"
    t.string "status", default: "connected", null: false
    t.datetime "token_expires_at"
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["user_id", "platform", "remote_account_id"], name: "index_social_accounts_identity", unique: true
    t.index ["user_id"], name: "index_social_accounts_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "name"
    t.string "password_digest", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "ai_reports", "users"
  add_foreign_key "failure_logs", "post_publications"
  add_foreign_key "failure_logs", "posts"
  add_foreign_key "failure_logs", "users"
  add_foreign_key "post_metrics", "post_publications"
  add_foreign_key "post_publications", "posts"
  add_foreign_key "post_publications", "social_accounts"
  add_foreign_key "posts", "users"
  add_foreign_key "social_accounts", "users"
end
