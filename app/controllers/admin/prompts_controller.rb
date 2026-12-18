# Admin/editor management of the DB-backed prompts services build LLM
# requests from (see Prompt). Deliberately not admin-only — editors are
# expected to tune prompt wording as part of the editorial workflow. Only an
# admin can change a prompt's model (`llm_model`) and web tools switch (`web_tools`).
class Admin::PromptsController < Admin::BaseController
  before_action :set_prompt, only: %i[show edit update revert]

  def index
    @prompts = Prompt.includes(:current_prompt_version).order(:key)
  end

  def show
    @versions = @prompt.prompt_versions.order(number: :desc)
  end

  def edit
    @llm_models = saved_llm_models
  end

  # Editing a prompt never overwrites its content in place — a changed
  # textarea creates a new PromptVersion (and becomes current); name/description
  # are plain metadata updated directly. Task.enqueue_* always reads
  # Prompt.current_version, so the very next generated task uses this edit.
  def update
    content = params.dig(:prompt, :content).to_s
    current = @prompt.current_prompt_version

    @prompt.add_version!(content, user: current_user) if current.nil? || content != current.content
    @prompt.update!(prompt_params)

    redirect_to admin_prompt_path(@prompt), notice: "Prompt saved."
  rescue ActiveRecord::RecordInvalid => e
    Sentry.capture_exception(e)
    @versions = @prompt.prompt_versions.order(number: :desc)
    @llm_models = saved_llm_models
    flash.now[:alert] = e.record.errors.full_messages.to_sentence
    render :edit, status: :unprocessable_entity
  end

  def revert
    version = @prompt.prompt_versions.find(params[:version_id])
    @prompt.revert_to!(version, user: current_user)
    redirect_to admin_prompt_path(@prompt), notice: "Reverted to version #{version.number}."
  end

  private

  def set_prompt = @prompt = Prompt.find(params[:id])

  # The models saved at the last refresh on /admin/settings, offered first.
  def saved_llm_models = LlmModel.order(offered: :desc, name: :asc).to_a
  # The model and web tools switch are admin-only; editors only tune wording and labels.
  def prompt_params
    permitted_fields = %i[name description]
    permitted_fields.push(:llm_model, :web_tools) if current_user.admin?
    params.require(:prompt).permit(*permitted_fields)
  end
end
