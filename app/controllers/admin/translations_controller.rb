class Admin::TranslationsController < Admin::BaseController
  include Pagy::Method

  before_action :set_translation, only: %i[show edit update rerun activate refine post_to_channel post_to_all_channels archive unarchive toggle_manual_edit]

  # Whitelisted sort keys -> SQL column expressions (guards against injection).
  SORT_COLUMNS = {
    "article" => "articles.title",
    "title"   => "translations.translated_title",
    "model"   => "translations.llm_model",
    "active"  => "translations.active",
    "status"  => "translations.status",
    "created" => "translations.created_at"
  }.freeze

  def index
    base = Translation.where(archived: params[:archived] == "1")
    @status_counts = base.group(:status).count
    @model_counts  = base.group(:llm_model).count
    @models        = @model_counts.keys.compact.sort

    translations = base.eager_load(:article) # LEFT JOIN: filter/sort on article columns
    translations = translations.where(status: params[:status])             if params[:status].present?
    translations = translations.where(llm_model: params[:model])           if params[:model].present?
    translations = translations.where(active: true)                        if params[:active] == "1"
    translations = translations.where.not(articles: { status: "posted" }) if params[:hide_posted] == "1"
    translations = translations.where(needs_manual_edit: true)             if params[:needs_manual_edit] == "1"
    if params[:q].present?
      like = "%#{params[:q]}%"
      translations = translations.where("LOWER(articles.title) LIKE LOWER(:q) OR LOWER(translations.translated_title) LIKE LOWER(:q)", q: like)
    end

    @pagy, @translations = pagy(translations.order(sort_clause))
  end

  def show
    @telegram_channels  = TelegramChannel.enabled.order(:name)
    @posted_channel_ids = @translation.telegram_posts.where(status: "posted").pluck(:telegram_channel_id)
    @queued_channel_ids = @translation.telegram_posts.where(status: "pending").pluck(:telegram_channel_id)
    @versions           = @translation.versions.order(created_at: :desc)
    @pending_edits      = @translation.pending_edits.pending.includes(:author).order(:created_at)
  end

  def edit
    @own_pending_edit  = apply_own_pending_edit(@translation)
    @article_image_url = ArticleImageFetcher.call(@translation.article) if @translation.article
  end

  def update
    return submit_translation_for_approval if current_user.edits_need_approval?

    if @translation.update(translation_params)
      redirect_to admin_translation_path(@translation), notice: "Translation saved."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def rerun
    Task.enqueue_translate(
      @translation.rewrite,
      server: @translation.ollama_server,
      model:  @translation.llm_model
    )
    redirect_to admin_article_path(@translation.article), notice: "Translation task re-created (#{@translation.llm_model})."
  end

  def activate
    @translation.activate!
    redirect_to admin_article_path(@translation.article), notice: "Translation ##{@translation.id} set as active."
  end

  def archive
    @translation.archive!
    redirect_to admin_article_path(@translation.article), notice: "Translation archived."
  end

  def unarchive
    @translation.unarchive!
    redirect_back fallback_location: admin_article_path(@translation.article),
                  notice: "Translation republished to portal."
  end

  def toggle_manual_edit
    if @translation.needs_manual_edit?
      @translation.clear_manual_edit!
      redirect_back fallback_location: admin_translation_path(@translation), notice: "Manual-edit flag cleared."
    else
      @translation.mark_for_manual_edit!
      redirect_back fallback_location: admin_translation_path(@translation), notice: "Flagged for manual editor review."
    end
  end

  def refine
    server, model = OllamaServer.pick(:refine)
    return redirect_to(admin_article_path(@translation.article),
      alert: "No Ollama servers with refine models configured.") unless server

    Task.enqueue_refine(@translation, server:, model:)
    redirect_to admin_article_path(@translation.article),
      notice: "Refine task created (#{server.name} / #{model})."
  end

  # Re-queue a translation task for every selected translation, reusing each
  # one's own server/model — same as the single #rerun action.
  def bulk_rerun
    translation_ids = Array(params[:translation_ids]).reject(&:blank?)
    return redirect_back(fallback_location: admin_translations_path, alert: "Select at least one translation.") if translation_ids.empty?

    Translation.where(id: translation_ids).find_each do |translation|
      Task.enqueue_translate(translation.rewrite, server: translation.ollama_server, model: translation.llm_model)
    end
    redirect_back fallback_location: admin_translations_path, notice: "Retranslation queued for #{translation_ids.size} translation(s)."
  end

  # Queue a refine task for every selected translation, mirroring the single
  # #refine action's server/model selection.
  def bulk_refine
    translation_ids = Array(params[:translation_ids]).reject(&:blank?)
    return redirect_back(fallback_location: admin_translations_path, alert: "Select at least one translation.") if translation_ids.empty?

    server, model = OllamaServer.pick(:refine)
    return redirect_back(fallback_location: admin_translations_path, alert: "No Ollama servers with refine models configured.") unless server

    Translation.where(id: translation_ids).find_each { |translation| Task.enqueue_refine(translation, server:, model:) }
    redirect_back fallback_location: admin_translations_path,
                  notice: "Refine task created for #{translation_ids.size} translation(s) (#{server.name} / #{model})."
  end

  def post_to_channel
    channel = TelegramChannel.find(params[:telegram_channel_id])
    result  = Publisher.post_to_channel(@translation, channel)

    redirect_back fallback_location: admin_translation_path(@translation),
                  notice: (result.message if result.success?),
                  alert:  (result.message unless result.success?)
  end

  def post_to_all_channels
    results = Publisher.post_to_all_channels(@translation)
    if results.empty?
      return redirect_back(fallback_location: admin_translation_path(@translation), alert: "No enabled channels to post to.")
    end

    succeeded_results, failed_results = results.partition(&:success?)
    redirect_back fallback_location: admin_translation_path(@translation),
                  notice: succeeded_results.map(&:message).join(" ").presence,
                  alert:  failed_results.map(&:message).join(" ").presence
  end

  private

  def submit_translation_for_approval
    pending_edit = submit_edit_for_approval(@translation, translation_params)
    if pending_edit.errors.none?
      redirect_to admin_translation_path(@translation), notice: "Your edit was submitted for approval. It goes live once an admin or editor approves it."
    else
      @own_pending_edit  = @translation.pending_edits.pending.find_by(author: current_user)
      @article_image_url = ArticleImageFetcher.call(@translation.article) if @translation.article
      flash.now[:alert]  = pending_edit.errors.full_messages.to_sentence
      render :edit, status: :unprocessable_entity
    end
  end

  def set_translation = @translation = Translation.includes(:article, :rewrite, :ollama_server).find(params[:id])
  def translation_params = params.require(:translation).permit(:translated_title, :translated_body)

  # ORDER BY clause from whitelisted params, newest-first as a stable tiebreaker.
  def sort_clause
    column    = SORT_COLUMNS[params[:sort]] || SORT_COLUMNS["created"]
    direction = params[:dir] == "asc" ? "asc" : "desc"
    order     = "#{column} #{direction}"
    order += ", translations.created_at desc" unless column == SORT_COLUMNS["created"]
    Arel.sql(order)
  end
end
