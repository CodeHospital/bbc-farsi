# LLM work runs only on llmondemand (llmarkt) now; the admin picks a model per
# prompt instead of per Ollama server. Before dropping the server settings,
# copy today's choices onto the prompts that have no model yet, using the
# same rule the app used (first enabled server by name with a model of that
# type, first model in its list):
#
#   rewrite_body, rewrite_title  ← rewrite models
#   translate                    ← translate models
#   refine_title, refine_body    ← refine models
#   analyze                      ← analyze models, else rewrite models
#   tag, feature                 ← refine models, else translate models
#
# `down` restores the table and columns, empty: the old server rows and
# links are not recoverable.
class MoveModelsToPromptsAndDropOllamaServers < ActiveRecord::Migration[8.0]
  MODEL_SOURCES = {
    "rewrite_body"  => %w[rewrite_models],
    "rewrite_title" => %w[rewrite_models],
    "translate"     => %w[translate_models],
    "refine_title"  => %w[refine_models],
    "refine_body"   => %w[refine_models],
    "analyze"       => %w[analyze_models rewrite_models],
    "tag"           => %w[refine_models translate_models],
    "feature"       => %w[refine_models translate_models]
  }.freeze

  def up
    copy_server_models_to_prompts if table_exists?(:ollama_servers)

    remove_reference :rewrites,     :ollama_server, index: true, if_exists: true
    remove_reference :translations, :ollama_server, index: true, if_exists: true
    remove_reference :tasks,        :ollama_server, index: true, if_exists: true
    drop_table :ollama_servers, if_exists: true
  end

  def down
    create_table :ollama_servers do |t|
      t.string  :name, null: false
      t.string  :url, null: false
      t.boolean :enabled, default: true, null: false
      t.text    :rewrite_models
      t.text    :translate_models
      t.text    :refine_models
      t.text    :analyze_models
      t.timestamps
    end
    add_reference :rewrites,     :ollama_server, index: true
    add_reference :translations, :ollama_server, index: true
    add_reference :tasks,        :ollama_server, index: true
  end

  private

  def copy_server_models_to_prompts
    servers = select_all(<<~SQL.squish).to_a
      SELECT rewrite_models, translate_models, refine_models, analyze_models
      FROM ollama_servers WHERE enabled = #{quoted_true} ORDER BY name
    SQL

    MODEL_SOURCES.each do |prompt_key, model_columns|
      model_name = first_model(servers, model_columns)
      next unless model_name

      execute <<~SQL.squish
        UPDATE prompts SET llm_model = #{quote(model_name)}, updated_at = CURRENT_TIMESTAMP
        WHERE key = #{quote(prompt_key)} AND (llm_model IS NULL OR llm_model = '')
      SQL
    end
  end

  # First model of the first column (in order) that any server has.
  def first_model(servers, model_columns)
    model_columns.each do |model_column|
      servers.each do |server|
        model_name = server[model_column].to_s.split(/[\n,]/).map(&:strip).reject(&:empty?).first
        return model_name if model_name
      end
    end
    nil
  end

  def quoted_true = connection.quoted_true
  def quote(value) = connection.quote(value)
end
