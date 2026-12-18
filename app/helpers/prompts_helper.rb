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

  # "On"/"Off" badge for the prompt's llmondemand web tools switch.
  def prompt_web_tools_badge(prompt)
    if prompt.web_tools
      tag.span(safe_join([ tag.i(class: "bi bi-globe"), " On" ]), class: "badge bg-success")
    else
      tag.span("Off", class: "badge bg-secondary")
    end
  end

  # <select> options for the admin model picker: the saved llmondemand
  # models (LlmModel), plus the prompt's own model if it isn't among them.
  def prompt_model_options(prompt, llm_models)
    options = llm_models.map { |llm_model| [ llm_model.picker_label, llm_model.name ] }
    if prompt.llm_model.present? && llm_models.none? { |llm_model| llm_model.name == prompt.llm_model }
      options.unshift([ "#{prompt.llm_model} (not in the saved llmondemand list)", prompt.llm_model ])
    end
    options
  end
end
