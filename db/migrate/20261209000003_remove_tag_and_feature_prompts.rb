# The `tag` and `feature` prompts are gone: topic tags come from the `analyze`
# task, and homepage featuring uses only the category/recency ranking
# (FeaturedSelector). Deletes their prompts (with version history) and any
# `tag`/`feature` tasks, plus the usage rows linking them. Irreversible.
# `articles.tags_generated_at` is kept: it only marks articles tagged by the
# old task.
class RemoveTagAndFeaturePrompts < ActiveRecord::Migration[8.0]
  REMOVED_KEYS = %w[tag feature].freeze

  def up
    removed_task_ids = "SELECT id FROM tasks WHERE kind IN ('tag', 'feature')"
    removed_version_ids = "SELECT prompt_versions.id FROM prompt_versions " \
                          "JOIN prompts ON prompts.id = prompt_versions.prompt_id " \
                          "WHERE prompts.key IN ('tag', 'feature')"

    execute "DELETE FROM prompt_version_usages WHERE task_id IN (#{removed_task_ids}) " \
            "OR prompt_version_id IN (#{removed_version_ids})"
    execute "DELETE FROM tasks WHERE kind IN ('tag', 'feature')"
    execute "UPDATE prompts SET current_prompt_version_id = NULL WHERE key IN ('tag', 'feature')"
    execute "DELETE FROM prompt_versions WHERE id IN (#{removed_version_ids})"
    execute "DELETE FROM prompts WHERE key IN ('tag', 'feature')"
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
