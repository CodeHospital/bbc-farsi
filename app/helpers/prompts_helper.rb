module PromptsHelper
  def prompt_version_actor(version)
    version.user&.username || "System (seed)"
  end

  # What a blank model means for this prompt right now, e.g.
  # "Default: qwen3:14b (Local)".
  def prompt_default_model_label(prompt)
    server, model = prompt.default_server_model
    return "Default (from Ollama server settings)" unless server

    "Default: #{model} (#{server.name})"
  end
end
