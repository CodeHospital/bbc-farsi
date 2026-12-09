# Admin-only settings. For now: the llmondemand model list, which is fetched
# only when an admin presses "Refresh models" here and then saved in
# LlmModel for the prompt model picker and the article comparison panels.
class Admin::SettingsController < Admin::BaseController
  before_action :require_admin!

  def show
    @llm_models          = LlmModel.order(offered: :desc, name: :asc)
    @last_refreshed_at   = LlmModel.last_refreshed_at
    @prompts_by_model    = Prompt.where.not(llm_model: nil).group_by(&:llm_model)
    @llmarkt_api_url     = Llmarkt.api_url
    @llmarkt_configured  = Llmarkt.enabled?
  end

  def refresh_llm_models
    result = LlmModel.refresh_from_llmondemand!
    notice = "llmondemand offers #{result[:offered_count]} model(s)."
    notice += " #{result[:withdrawn_count]} saved model(s) are no longer offered." if result[:withdrawn_count].positive?
    redirect_to admin_settings_path, notice:
  rescue LlmModel::RefreshFailed => e
    Sentry.capture_exception(e)
    redirect_to admin_settings_path, alert: "Couldn't refresh the models: #{e.message}"
  end
end
