# The models llmondemand (llmarkt) currently offers, for the admin's per-prompt
# model picker. Cached for CACHE_TTL so the prompt pages don't call the API on
# every load; an API failure gives an empty list (the picker then falls back
# to a free-text field) and is not cached.
module LlmModels
  module_function

  CACHE_KEY = "llm_models/available".freeze
  CACHE_TTL = 10.minutes

  # [{ name:, display_name:, worker_count:, supports_vision: }, ...] sorted by name.
  def available
    return [] unless Llmarkt.enabled?

    Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_TTL, skip_nil: true) { fetch_models } || []
  end

  def refresh!
    Rails.cache.delete(CACHE_KEY)
    available
  end

  def find(model_name)
    available.find { |grid_model| grid_model[:name] == model_name }
  end

  # Returns nil on failure so Rails.cache skips storing it.
  def fetch_models
    LlmarktClient.list_models.filter_map do |grid_model|
      model_name = grid_model["name"].to_s
      next if model_name.empty?

      {
        name:            model_name,
        display_name:    grid_model["display_name"].presence || model_name,
        worker_count:    grid_model["worker_count"].to_i,
        supports_vision: grid_model["supports_vision"] == true
      }
    end.sort_by { |grid_model| grid_model[:name] }
  rescue LlmarktClient::Error => e
    Rails.logger.warn("LlmModels.fetch_models: #{e.message}")
    nil
  end
end
