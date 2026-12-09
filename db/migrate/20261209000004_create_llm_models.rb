# The models llmondemand offers, saved when an admin presses "Refresh models"
# on /admin/settings (LlmModel.refresh_from_llmondemand!). Pages read this
# table; nothing fetches the list on its own. `offered` is false for a model
# llmondemand didn't list at the last refresh (kept so prompts that use it
# still show it).
class CreateLlmModels < ActiveRecord::Migration[8.0]
  def change
    create_table :llm_models do |t|
      t.string   :name, null: false
      t.string   :display_name
      t.string   :family
      t.integer  :worker_count, null: false, default: 0
      t.boolean  :supports_vision, null: false, default: false
      t.boolean  :offered, null: false, default: true
      t.datetime :last_offered_at
      t.timestamps
    end
    add_index :llm_models, :name, unique: true
  end
end
