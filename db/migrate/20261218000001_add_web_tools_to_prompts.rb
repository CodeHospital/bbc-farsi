# Per-prompt switch for llmondemand's web tools (web_search / web_fetch).
# On by default, matching what every job sent before this column existed.
class AddWebToolsToPrompts < ActiveRecord::Migration[8.0]
  def change
    add_column :prompts, :web_tools, :boolean, default: true, null: false
  end
end
