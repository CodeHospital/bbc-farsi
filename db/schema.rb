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

ActiveRecord::Schema[8.0].define(version: 2026_12_09_000001) do
  create_table "article_reports", force: :cascade do |t|
    t.integer "article_id", null: false
    t.string "reason", null: false
    t.text "details"
    t.string "edition", limit: 2, default: "fa", null: false
    t.string "status", default: "open", null: false
    t.integer "reviewer_id"
    t.datetime "reviewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id"], name: "index_article_reports_on_article_id"
    t.index ["reviewer_id"], name: "index_article_reports_on_reviewer_id"
    t.index ["status", "created_at"], name: "index_article_reports_on_status_and_created_at"
  end

  create_table "article_tags", force: :cascade do |t|
    t.integer "article_id", null: false
    t.integer "tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "tag_id"], name: "index_article_tags_on_article_id_and_tag_id", unique: true
    t.index ["article_id"], name: "index_article_tags_on_article_id"
    t.index ["tag_id"], name: "index_article_tags_on_tag_id"
  end

  create_table "article_views", force: :cascade do |t|
    t.integer "article_id", null: false
    t.integer "translation_id"
    t.string "country_code", limit: 2
    t.string "edition", limit: 2, default: "fa", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.string "country_name"
    t.string "city_name"
    t.index ["article_id", "created_at"], name: "index_article_views_on_article_id_and_created_at"
    t.index ["article_id"], name: "index_article_views_on_article_id"
    t.index ["country_code"], name: "index_article_views_on_country_code"
    t.index ["created_at"], name: "index_article_views_on_created_at"
  end

  create_table "articles", force: :cascade do |t|
    t.integer "feed_id", null: false
    t.string "title"
    t.string "url"
    t.text "description"
    t.datetime "published_at"
    t.string "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "archived", default: false, null: false
    t.string "slug"
    t.integer "bias_left_percent"
    t.integer "bias_center_percent"
    t.integer "bias_right_percent"
    t.integer "factual_percent"
    t.integer "speculative_percent"
    t.text "analysis_reasoning"
    t.string "analysis_status"
    t.datetime "analyzed_at"
    t.string "image_url"
    t.datetime "image_resolved_at"
    t.datetime "tags_generated_at"
    t.text "analysis_reasoning_fa"
    t.index ["feed_id"], name: "index_articles_on_feed_id"
    t.index ["image_resolved_at"], name: "index_articles_on_image_resolved_at"
    t.index ["slug"], name: "index_articles_on_slug", unique: true
    t.index ["url"], name: "index_articles_on_url", unique: true
  end

  create_table "edit_links", force: :cascade do |t|
    t.integer "article_id", null: false
    t.integer "created_by_id", null: false
    t.string "token", null: false
    t.string "note"
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "single_use", default: false, null: false
    t.datetime "used_at"
    t.index ["article_id"], name: "index_edit_links_on_article_id"
    t.index ["created_by_id"], name: "index_edit_links_on_created_by_id"
    t.index ["token"], name: "index_edit_links_on_token", unique: true
  end

  create_table "feed_autopost_channels", force: :cascade do |t|
    t.integer "feed_id", null: false
    t.integer "telegram_channel_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feed_id", "telegram_channel_id"], name: "index_feed_autopost_channels_on_feed_and_channel", unique: true
    t.index ["feed_id"], name: "index_feed_autopost_channels_on_feed_id"
    t.index ["telegram_channel_id"], name: "index_feed_autopost_channels_on_telegram_channel_id"
  end

  create_table "feeds", force: :cascade do |t|
    t.string "name"
    t.string "url"
    t.string "category"
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "source", default: "bbc", null: false
    t.integer "fetch_hour"
    t.datetime "last_scheduled_fetch_at"
    t.string "name_fa"
    t.integer "tag_id"
    t.integer "publisher_id", null: false
    t.index ["publisher_id"], name: "index_feeds_on_publisher_id"
    t.index ["tag_id"], name: "index_feeds_on_tag_id"
    t.index ["url"], name: "index_feeds_on_url", unique: true
  end

  create_table "ip_geolocations", force: :cascade do |t|
    t.string "ip", null: false
    t.string "country_name"
    t.string "city_name"
    t.integer "lookups_count", default: 0, null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["country_name"], name: "index_ip_geolocations_on_country_name"
    t.index ["ip"], name: "index_ip_geolocations_on_ip", unique: true
  end

  create_table "news_publishers", force: :cascade do |t|
    t.string "name", null: false
    t.string "name_fa"
    t.string "domain"
    t.string "url"
    t.string "country_code", limit: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_news_publishers_on_name", unique: true
  end

  create_table "ollama_servers", force: :cascade do |t|
    t.string "name", null: false
    t.string "url", null: false
    t.boolean "enabled", default: true, null: false
    t.text "rewrite_models"
    t.text "translate_models"
    t.text "refine_models"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "analyze_models"
  end

  create_table "pending_edits", force: :cascade do |t|
    t.string "editable_type", null: false
    t.integer "editable_id", null: false
    t.integer "author_id"
    t.integer "reviewer_id"
    t.json "proposed_changes", default: {}, null: false
    t.json "base_values", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.text "review_note"
    t.datetime "reviewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "edit_link_id"
    t.string "guest_name"
    t.string "guest_email"
    t.string "guest_phone"
    t.string "guest_ip"
    t.string "guest_country_name"
    t.string "guest_city_name"
    t.index ["author_id"], name: "index_pending_edits_on_author_id"
    t.index ["edit_link_id"], name: "index_pending_edits_on_edit_link_id"
    t.index ["editable_type", "editable_id"], name: "index_pending_edits_on_editable"
    t.index ["reviewer_id"], name: "index_pending_edits_on_reviewer_id"
    t.index ["status"], name: "index_pending_edits_on_status"
  end

  create_table "prompt_version_usages", force: :cascade do |t|
    t.integer "prompt_version_id", null: false
    t.integer "task_id", null: false
    t.string "request_key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["prompt_version_id"], name: "index_prompt_version_usages_on_prompt_version_id"
    t.index ["task_id", "request_key"], name: "index_prompt_version_usages_on_task_id_and_request_key", unique: true
    t.index ["task_id"], name: "index_prompt_version_usages_on_task_id"
  end

  create_table "prompt_versions", force: :cascade do |t|
    t.integer "prompt_id", null: false
    t.integer "number", null: false
    t.text "content", null: false
    t.integer "user_id"
    t.string "change_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["prompt_id", "number"], name: "index_prompt_versions_on_prompt_id_and_number", unique: true
    t.index ["prompt_id"], name: "index_prompt_versions_on_prompt_id"
    t.index ["user_id"], name: "index_prompt_versions_on_user_id"
  end

  create_table "prompts", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "current_prompt_version_id"
    t.string "llm_model"
    t.index ["current_prompt_version_id"], name: "index_prompts_on_current_prompt_version_id"
    t.index ["key"], name: "index_prompts_on_key", unique: true
  end

  create_table "rewrites", force: :cascade do |t|
    t.integer "article_id", null: false
    t.text "content"
    t.string "llm_model"
    t.string "status", default: "pending", null: false
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "active", default: false, null: false
    t.boolean "archived", default: false, null: false
    t.integer "ollama_server_id"
    t.string "rewritten_title"
    t.index ["article_id"], name: "index_rewrites_on_article_id"
    t.index ["ollama_server_id"], name: "index_rewrites_on_ollama_server_id"
  end

  create_table "search_queries", force: :cascade do |t|
    t.string "keyword", null: false
    t.string "edition", limit: 2, default: "fa", null: false
    t.integer "results_count", default: 0, null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["created_at"], name: "index_search_queries_on_created_at"
    t.index ["keyword"], name: "index_search_queries_on_keyword"
  end

  create_table "skip_phrases", force: :cascade do |t|
    t.string "phrase", null: false
    t.string "match_field", default: "title", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["match_field", "phrase"], name: "index_skip_phrases_on_match_field_and_phrase", unique: true
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", limit: 1024, null: false
    t.binary "payload", limit: 536870912, null: false
    t.datetime "created_at", null: false
    t.integer "channel_hash", limit: 8, null: false
    t.index ["channel"], name: "index_solid_cable_messages_on_channel"
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.binary "key", limit: 1024, null: false
    t.binary "value", limit: 536870912, null: false
    t.datetime "created_at", null: false
    t.integer "key_hash", limit: 8, null: false
    t.integer "byte_size", limit: 4, null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "story_animation_runs", force: :cascade do |t|
    t.date "day", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.datetime "planned_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["day"], name: "index_story_animation_runs_on_day", unique: true
    t.index ["ends_at"], name: "index_story_animation_runs_on_ends_at"
  end

  create_table "story_animation_settings", force: :cascade do |t|
    t.string "send_time", limit: 5, default: "00:00", null: false
    t.string "time_zone", default: "Asia/Tehran", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "story_animation_views", force: :cascade do |t|
    t.integer "story_animation_id", null: false
    t.date "day", null: false
    t.integer "count", default: 0, null: false
    t.index ["day"], name: "index_story_animation_views_on_day"
    t.index ["story_animation_id", "day"], name: "index_story_animation_views_on_story_animation_id_and_day", unique: true
    t.index ["story_animation_id"], name: "index_story_animation_views_on_story_animation_id"
  end

  create_table "story_animations", force: :cascade do |t|
    t.integer "story_animation_run_id", null: false
    t.string "bubble_key", null: false
    t.string "name", null: false
    t.integer "part", default: 1, null: false
    t.integer "total_parts", default: 1, null: false
    t.integer "position", null: false
    t.json "translation_ids", null: false
    t.string "status", default: "pending", null: false
    t.boolean "published", default: true, null: false
    t.string "file_key"
    t.integer "story_count", default: 0, null: false
    t.integer "attempts", default: 0, null: false
    t.text "error_message"
    t.datetime "claimed_at"
    t.datetime "sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status"], name: "index_story_animations_on_status"
    t.index ["story_animation_run_id", "bubble_key", "part"], name: "index_story_animations_on_run_bubble_part", unique: true
    t.index ["story_animation_run_id"], name: "index_story_animations_on_story_animation_run_id"
  end

  create_table "tag_aliases", force: :cascade do |t|
    t.integer "tag_id", null: false
    t.string "language", limit: 2, null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["language", "name"], name: "index_tag_aliases_on_language_and_name", unique: true
    t.index ["tag_id"], name: "index_tag_aliases_on_tag_id"
  end

  create_table "tags", force: :cascade do |t|
    t.string "name_fa"
    t.string "name_en"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name_en"], name: "index_tags_on_name_en", unique: true
    t.index ["name_fa"], name: "index_tags_on_name_fa", unique: true
  end

  create_table "tasks", force: :cascade do |t|
    t.string "kind", null: false
    t.string "status", default: "pending", null: false
    t.string "target_type", null: false
    t.integer "target_id", null: false
    t.integer "ollama_server_id"
    t.string "model"
    t.json "requests"
    t.json "responses"
    t.boolean "chain_translate", default: true, null: false
    t.boolean "chain_autopost", default: true, null: false
    t.text "error_message"
    t.integer "attempts", default: 0, null: false
    t.datetime "claimed_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "priority", default: 0, null: false
    t.boolean "chain_refine", default: true, null: false
    t.string "external_job_id"
    t.index ["external_job_id"], name: "index_tasks_on_external_job_id"
    t.index ["ollama_server_id"], name: "index_tasks_on_ollama_server_id"
    t.index ["status", "created_at"], name: "index_tasks_on_status_and_created_at"
    t.index ["status", "priority", "created_at"], name: "index_tasks_on_status_and_priority_and_created_at"
    t.index ["target_type", "target_id"], name: "index_tasks_on_target_type_and_target_id"
  end

  create_table "telegram_admin_notifications", force: :cascade do |t|
    t.integer "translation_id", null: false
    t.string "chat_id", null: false
    t.bigint "message_id", null: false
    t.string "status", default: "sent", null: false
    t.string "last_action"
    t.string "actioned_by"
    t.datetime "actioned_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["translation_id"], name: "index_telegram_admin_notifications_on_translation_id"
  end

  create_table "telegram_channels", force: :cascade do |t|
    t.string "name"
    t.string "token"
    t.string "channel_id"
    t.boolean "enabled", default: true, null: false
    t.boolean "autopost", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "provider", default: "telegram", null: false
    t.string "api_base_url"
    t.string "custom_provider_name"
    t.string "message_format"
    t.string "account_id"
    t.string "client_key"
    t.string "client_secret"
    t.text "footer"
  end

  create_table "telegram_posts", force: :cascade do |t|
    t.integer "translation_id", null: false
    t.integer "telegram_channel_id", null: false
    t.datetime "posted_at"
    t.string "status"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "priority", default: 0, null: false
    t.index ["telegram_channel_id"], name: "index_telegram_posts_on_telegram_channel_id"
    t.index ["translation_id", "telegram_channel_id"], name: "index_telegram_posts_on_translation_and_channel", unique: true
    t.index ["translation_id"], name: "index_telegram_posts_on_translation_id"
  end

  create_table "translations", force: :cascade do |t|
    t.integer "article_id", null: false
    t.integer "rewrite_id", null: false
    t.string "translated_title"
    t.text "translated_body"
    t.string "llm_model"
    t.string "prompt_name"
    t.string "status", default: "pending", null: false
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "active", default: false, null: false
    t.boolean "archived", default: false, null: false
    t.integer "ollama_server_id"
    t.string "slug"
    t.boolean "needs_manual_edit", default: false, null: false
    t.index ["article_id"], name: "index_translations_on_article_id"
    t.index ["ollama_server_id"], name: "index_translations_on_ollama_server_id"
    t.index ["rewrite_id"], name: "index_translations_on_rewrite_id"
    t.index ["slug"], name: "index_translations_on_slug", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "username", null: false
    t.string "name"
    t.string "password_digest", null: false
    t.string "role", default: "editor", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email"
    t.boolean "requires_edit_approval", default: false, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.string "item_type", null: false
    t.integer "item_id", null: false
    t.string "event", null: false
    t.string "whodunnit"
    t.text "object"
    t.text "object_changes"
    t.datetime "created_at"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  add_foreign_key "article_reports", "articles"
  add_foreign_key "article_reports", "users", column: "reviewer_id"
  add_foreign_key "article_tags", "articles"
  add_foreign_key "article_tags", "tags"
  add_foreign_key "article_views", "articles"
  add_foreign_key "articles", "feeds"
  add_foreign_key "edit_links", "articles"
  add_foreign_key "edit_links", "users", column: "created_by_id"
  add_foreign_key "feed_autopost_channels", "feeds"
  add_foreign_key "feed_autopost_channels", "telegram_channels"
  add_foreign_key "feeds", "news_publishers", column: "publisher_id"
  add_foreign_key "feeds", "tags"
  add_foreign_key "pending_edits", "edit_links"
  add_foreign_key "pending_edits", "users", column: "author_id"
  add_foreign_key "pending_edits", "users", column: "reviewer_id"
  add_foreign_key "prompt_version_usages", "prompt_versions"
  add_foreign_key "prompt_version_usages", "tasks"
  add_foreign_key "prompt_versions", "prompts"
  add_foreign_key "prompt_versions", "users"
  add_foreign_key "prompts", "prompt_versions", column: "current_prompt_version_id"
  add_foreign_key "rewrites", "articles"
  add_foreign_key "story_animation_views", "story_animations"
  add_foreign_key "story_animations", "story_animation_runs"
  add_foreign_key "tag_aliases", "tags"
  add_foreign_key "telegram_admin_notifications", "translations"
  add_foreign_key "telegram_posts", "telegram_channels"
  add_foreign_key "telegram_posts", "translations"
  add_foreign_key "translations", "articles"
  add_foreign_key "translations", "rewrites"
end
