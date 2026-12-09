# A model llmondemand (llmarkt) offers, as saved at the last refresh. The list
# is only fetched when an admin presses "Refresh models" on /admin/settings
# (`refresh_from_llmondemand!`); the prompt model picker and the article
# comparison panels read this table and never call the API themselves.
class LlmModel < ApplicationRecord
  validates :name, presence: true, uniqueness: true

  scope :offered,      -> { where(offered: true) }
  scope :alphabetical, -> { order(:name) }

  # Raised when the refresh can't reach llmondemand or it isn't configured.
  class RefreshFailed < StandardError; end

  # Fetches GET {llmarkt_api_url}/models and saves it: listed models are
  # added or updated and marked offered; saved models it no longer lists are
  # kept but marked not offered (a prompt may still use one). Returns
  # { offered_count:, withdrawn_count: }.
  def self.refresh_from_llmondemand!(now: Time.current)
    raise RefreshFailed, "llmondemand (llmarkt) is not configured — set llmarkt_api_url, llmarkt_api_key and app_base_url." unless Llmarkt.enabled?

    listed_models = LlmarktClient.list_models.filter_map { |grid_model| attributes_from_grid(grid_model) }.uniq { |attrs| attrs[:name] }
    transaction do
      listed_models.each do |attrs|
        find_or_initialize_by(name: attrs[:name]).update!(attrs.merge(offered: true, last_offered_at: now))
      end
      withdrawn_count = offered.where.not(name: listed_models.pluck(:name)).update_all(offered: false, worker_count: 0, updated_at: now)
      { offered_count: listed_models.size, withdrawn_count: }
    end
  rescue LlmarktClient::Error => e
    raise RefreshFailed, e.message
  end

  def self.attributes_from_grid(grid_model)
    model_name = grid_model["name"].to_s.strip
    return if model_name.empty?

    {
      name:            model_name,
      display_name:    grid_model["display_name"].presence || model_name,
      family:          grid_model["family"].presence,
      worker_count:    grid_model["worker_count"].to_i,
      supports_vision: grid_model["supports_vision"] == true
    }
  end

  # When the list was last refreshed (nil if never).
  def self.last_refreshed_at = maximum(:last_offered_at)

  # "Qwen3 14B — qwen3:14b · 3 workers", for pickers.
  def picker_label
    label = display_name.blank? || display_name == name ? name : "#{display_name} — #{name}"
    offered? ? "#{label} · #{worker_count} #{'worker'.pluralize(worker_count)}" : "#{label} (not offered at the last refresh)"
  end
end
