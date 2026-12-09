# Optional per-prompt LLM model override (admin-editable). Blank means "use the
# model picked from the Ollama server settings", as before.
class AddLlmModelToPrompts < ActiveRecord::Migration[8.0]
  def change
    add_column :prompts, :llm_model, :string
  end
end
