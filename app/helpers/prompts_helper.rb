module PromptsHelper
  def prompt_version_actor(version)
    version.user&.username || "System (seed)"
  end

  # The prompt's model for lists, or what a blank one falls back to.
  def prompt_model_summary(prompt)
    return tag.code(prompt.llm_model) if prompt.llm_model.present?

    fallback_model = prompt.effective_llm_model
    if fallback_model
      safe_join([ tag.span("same as the #{prompt.stage} task: ", class: "text-muted small"), tag.code(fallback_model) ])
    else
      tag.span("not set — #{prompt.stage} tasks can't run", class: "badge bg-danger")
    end
  end

  # <select> options for the admin model picker: llmondemand's current models
  # ("Qwen3 14B — qwen3:14b · 3 workers"), plus the prompt's own model if the
  # grid no longer offers it.
  def prompt_model_options(prompt, grid_models)
    options = grid_models.map do |grid_model|
      label = grid_model[:display_name] == grid_model[:name] ? grid_model[:name] : "#{grid_model[:display_name]} — #{grid_model[:name]}"
      [ "#{label} · #{pluralize(grid_model[:worker_count], 'worker')}", grid_model[:name] ]
    end
    if prompt.llm_model.present? && grid_models.none? { |grid_model| grid_model[:name] == prompt.llm_model }
      options.unshift([ "#{prompt.llm_model} (not offered by llmondemand right now)", prompt.llm_model ])
    end
    options
  end
end
