class CreateStoryAnimations < ActiveRecord::Migration[8.0]
  def change
    create_table :story_animation_settings do |t|
      t.string :send_time, null: false, default: "00:00", limit: 5
      t.string :time_zone, null: false, default: "Asia/Tehran"
      t.timestamps
    end

    create_table :story_animation_runs do |t|
      t.date :day, null: false
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.datetime :planned_at
      t.timestamps
      t.index :day, unique: true
      t.index :ends_at
    end

    create_table :story_animations do |t|
      t.references :story_animation_run, null: false, foreign_key: true
      t.string :bubble_key, null: false
      t.string :name, null: false
      t.integer :part, null: false, default: 1
      t.integer :total_parts, null: false, default: 1
      t.integer :position, null: false
      t.json :translation_ids, null: false
      t.string :status, null: false, default: "pending"
      t.boolean :published, null: false, default: true
      t.string :file_key
      t.integer :story_count, null: false, default: 0
      t.integer :attempts, null: false, default: 0
      t.text :error_message
      t.datetime :claimed_at
      t.datetime :sent_at
      t.timestamps
      t.index %i[story_animation_run_id bubble_key part], unique: true, name: "index_story_animations_on_run_bubble_part"
      t.index :status
    end

    create_table :story_animation_views do |t|
      t.references :story_animation, null: false, foreign_key: true
      t.date :day, null: false
      t.integer :count, null: false, default: 0
      t.index %i[story_animation_id day], unique: true
      t.index :day
    end
  end
end
