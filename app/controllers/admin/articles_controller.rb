class Admin::ArticlesController < Admin::BaseController
  include Pagy::Method

  before_action :set_article, only: %i[show rewrite multi_rewrite translate translate_original multi_translate archive unarchive bump_priority analyze update_analysis]
  before_action :require_admin!, only: :reanalyze_all

  SORT_COLUMNS = {
    "title"     => "articles.title",
    "feed"      => "feeds.name",
    "published" => "articles.published_at",
    "status"    => "articles.status",
    "created"   => "articles.created_at"
  }.freeze

  def index
    new_count = FeedIngestor.run if params[:trigger_fetch]

    base = Article.where(archived: params[:archived] == "1")
    @status_counts = base.group(:status).count
    @feed_counts   = base.group(:feed_id).count

    articles = base.eager_load(:feed) # LEFT JOIN needed for feed-name sort/filter
    articles = articles.where(status: params[:status])   if params[:status].present?
    articles = articles.where(feed_id: params[:feed_id]) if params[:feed_id].present?
    articles = articles.where.not(status: "posted")      if params[:hide_posted] == "1"
    if params[:q].present?
      search_pattern = "%#{params[:q]}%"
      if params[:q].match?(/[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿]/)
        articles = articles
          .left_joins(:translations)
          .where("LOWER(translations.translated_title) LIKE LOWER(?)", search_pattern)
          .distinct
      else
        articles = articles.where(
          "LOWER(articles.title) LIKE LOWER(?) OR LOWER(articles.description) LIKE LOWER(?)",
          search_pattern, search_pattern
        )
      end
    end

    @pagy, @articles = pagy(articles.order(sort_clause))
    @feeds = Feed.order(:name)

    # Preload one published translation per displayed article for portal preview links.
    article_ids = @articles.map(&:id)
    @portal_translation_by_article_id = Translation.completed
      .where(archived: false, article_id: article_ids)
      .where.not(translated_title: [ nil, "" ])
      .order(created_at: :desc)
      .group_by(&:article_id)
      .transform_values(&:first)

    flash.now[:notice] = "Fetched #{new_count} new article(s)." if params[:trigger_fetch]
    redirect_to admin_articles_path(archived: params[:archived]) if params[:trigger_fetch] && request.format.html?
  end

  def show
    @rewrites       = @article.rewrites.where.not(llm_model: Article::ORIGINAL_REWRITE_MODEL)
                                        .includes(:ollama_server).order(created_at: :desc)
    @translations   = @article.translations.includes(:ollama_server).order(created_at: :desc)
    @ollama_servers = OllamaServer.enabled.order(:name)
    @telegram_channels = TelegramChannel.enabled.order(:name)
    @tag_suggestions = current_user.can_edit_tags? ? Tag.alphabetical.limit(1000) : Tag.none

    # Best published translation for the portal preview button.
    @portal_translation = @translations.find { |t|
      t.status == "completed" && t.translated_title.present? && !t.archived?
    }

    # True when at least one completed translation with Persian text is visible on
    # the Farsi portal (drives the Unpublish/Republish button state).
    @farsi_portal_visible = @portal_translation.present?

    posted_rows = TelegramPost.where(translation: @translations, status: "posted")
                               .pluck(:translation_id, :telegram_channel_id)
    @posted_channel_ids_by_translation = posted_rows.group_by(&:first)
                                                     .transform_values { |rows| rows.map(&:last) }

    queued_rows = TelegramPost.where(translation: @translations, status: "pending")
                               .pluck(:translation_id, :telegram_channel_id)
    @queued_channel_ids_by_translation = queued_rows.group_by(&:first)
                                                     .transform_values { |rows| rows.map(&:last) }

    @article_tasks   = queue_tasks_for_article
    @task_by_target  = @article_tasks.index_by { |task| [ task.target_type, task.target_id ] }

    @edit_links = @article.edit_links.includes(:created_by).newest_first
    @edit_link_submission_counts = PendingEdit.where(edit_link_id: @edit_links.map(&:id)).group(:edit_link_id).count

    @include_system_history = params[:history] == "all"
    edit_history            = ArticleEditHistory.new(@article, include_system: @include_system_history)
    @edit_history_entries   = edit_history.entries
    @hidden_system_changes  = edit_history.hidden_system_count

    @pagy, @article_views = pagy(@article.article_views.order(created_at: :desc))
  end

  def rewrite
    server, model = OllamaServer.pick(:rewrite)
    return redirect_to(admin_article_path(@article), alert: "No Ollama servers with rewrite models configured.") unless server
    Task.enqueue_rewrite(@article, server:, model:)
    redirect_to admin_article_path(@article), notice: "Rewrite task created (#{server.name} / #{model})."
  end

  def multi_rewrite
    targets = Array(params[:targets]).reject(&:blank?)
    return redirect_to(admin_article_path(@article), alert: "Select at least one target.") if targets.empty?

    targets.each do |target|
      server_id_str, model = target.split("|", 2)
      server = OllamaServer.find_by(id: server_id_str.to_i)
      # The admin picked this model to compare it: don't let a prompt override replace it.
      Task.enqueue_rewrite(@article, server:, model:, chain_translate: false, use_prompt_models: false)
    end
    redirect_to admin_article_path(@article), notice: "#{targets.size} rewrite task(s) created."
  end

  def translate
    rewrite = @article.rewrites.completed.last
    source  = "latest rewrite"
    unless rewrite
      rewrite = @article.original_rewrite!
      source  = "original article"
    end

    server, model = OllamaServer.pick(:translate)
    return redirect_to(admin_article_path(@article), alert: "No Ollama servers with translate models configured.") unless server

    Task.enqueue_translate(rewrite, server:, model:)
    redirect_to admin_article_path(@article), notice: "Translation task created from #{source} (#{server.name} / #{model})."
  end

  def translate_original
    rewrite = @article.original_rewrite!

    server, model = OllamaServer.pick(:translate)
    return redirect_to(admin_article_path(@article), alert: "No Ollama servers with translate models configured.") unless server

    Task.enqueue_translate(rewrite, server:, model:)
    redirect_to admin_article_path(@article), notice: "Translation task created from original article (#{server.name} / #{model})."
  end

  def multi_translate
    targets    = Array(params[:targets]).reject(&:blank?)
    rewrite_id = params[:rewrite_id].presence
    return redirect_to(admin_article_path(@article), alert: "Select at least one target.") if targets.empty?

    rewrite =
      if rewrite_id == "original"
        @article.original_rewrite!
      elsif rewrite_id
        @article.rewrites.find_by(id: rewrite_id)
      else
        @article.rewrites.completed.last || @article.original_rewrite!
      end
    return redirect_to(admin_article_path(@article), alert: "No completed rewrite found.") unless rewrite

    targets.each do |target|
      server_id_str, model = target.split("|", 2)
      server = OllamaServer.find_by(id: server_id_str.to_i)
      # The admin picked this model to compare it: don't let a prompt override replace it.
      Task.enqueue_translate(rewrite, server:, model:, chain_refine: false, use_prompt_models: false)
    end
    redirect_to admin_article_path(@article), notice: "#{targets.size} translation task(s) created."
  end

  # Queue a rewrite task for every selected article, mirroring the single
  # #rewrite action's server/model selection.
  def bulk_rewrite
    article_ids = Array(params[:article_ids]).reject(&:blank?)
    return redirect_back(fallback_location: admin_articles_path, alert: "Select at least one article.") if article_ids.empty?

    server, model = OllamaServer.pick(:rewrite)
    return redirect_back(fallback_location: admin_articles_path, alert: "No Ollama servers with rewrite models configured.") unless server

    Article.where(id: article_ids).find_each { |article| Task.enqueue_rewrite(article, server:, model:) }
    redirect_back fallback_location: admin_articles_path,
                  notice: "Rewrite task created for #{article_ids.size} article(s) (#{server.name} / #{model})."
  end

  # Queue a translation task for every selected article, mirroring the single
  # #translate action: uses each article's latest completed rewrite, falling
  # back to a pass-through "original" rewrite when none exists yet.
  def bulk_translate
    article_ids = Array(params[:article_ids]).reject(&:blank?)
    return redirect_back(fallback_location: admin_articles_path, alert: "Select at least one article.") if article_ids.empty?

    server, model = OllamaServer.pick(:translate)
    return redirect_back(fallback_location: admin_articles_path, alert: "No Ollama servers with translate models configured.") unless server

    Article.where(id: article_ids).find_each do |article|
      rewrite = article.rewrites.completed.last || article.original_rewrite!
      Task.enqueue_translate(rewrite, server:, model:)
    end
    redirect_back fallback_location: admin_articles_path,
                  notice: "Translation task created for #{article_ids.size} article(s) (#{server.name} / #{model})."
  end

  # Queue (or re-queue) the AI bias/fact analysis of the original article.
  def analyze
    server, model = OllamaServer.pick_for_analysis
    return redirect_back(fallback_location: admin_article_path(@article), alert: "No Ollama servers with analysis or rewrite models configured.") unless server

    Task.enqueue_analyze(@article, server:, model:)
    redirect_back fallback_location: admin_article_path(@article),
                  notice: "Analysis task created (#{server.name} / #{model})."
  end

  # Admin override of the AI analysis. Each split must sum to 100 (validated
  # on Article); an edited analysis counts as completed.
  def update_analysis
    if @article.update(analysis_params.merge(analysis_status: "completed", analyzed_at: @article.analyzed_at || Time.current))
      redirect_to admin_article_path(@article), notice: "Analysis updated."
    else
      redirect_to admin_article_path(@article), alert: "Analysis not saved: #{@article.errors.full_messages.to_sentence}"
    end
  end

  def bulk_analyze
    article_ids = Array(params[:article_ids]).reject(&:blank?)
    return redirect_back(fallback_location: admin_articles_path, alert: "Select at least one article.") if article_ids.empty?

    enqueue_analysis_for(Article.where(id: article_ids), notice_label: "selected")
  end

  # Backfill: analyze every non-archived article that has no analysis yet
  # (or whose analysis failed). Same work as `bin/rails bbc:analyze`.
  def analyze_missing
    enqueue_analysis_for(ArticleAnalyzer.unanalyzed_candidates, notice_label: "unanalyzed")
  end

  # Re-analyze every non-archived article (e.g. after the analyze prompt
  # changed). Same work as `bin/rails bbc:reanalyze`. Queued at low priority
  # and skipping articles whose analysis is already queued.
  def reanalyze_all
    enqueue_analysis_for(ArticleAnalyzer.reanalysis_candidates, notice_label: "non-archived",
                         priority: ArticleAnalyzer::REANALYSIS_PRIORITY)
  end

  def bump_priority
    rewrite_tasks     = Task.pending.where(target_type: "Rewrite",
                                           target_id: @article.rewrites.select(:id))
    translation_tasks = Task.pending.where(target_type: "Translation",
                                           target_id: @article.translations.select(:id))
    bumped_count = rewrite_tasks.or(translation_tasks).update_all("priority = priority + 1")
    if bumped_count > 0
      redirect_back fallback_location: admin_articles_path,
                    notice: "Bumped priority on #{bumped_count} pending task(s) for this article."
    else
      redirect_back fallback_location: admin_articles_path,
                    alert: "No pending tasks found for this article."
    end
  end

  def archive
    @article.translations.update_all(archived: true)
    redirect_to admin_article_path(@article), notice: "Article hidden from the Farsi portal. It remains visible on the English portal."
  end

  def unarchive
    @article.translations.update_all(archived: false)
    redirect_to admin_article_path(@article), notice: "Article republished to the Farsi portal."
  end

  private

  def set_article = @article = Article.find(params[:id])

  def analysis_params
    params.require(:article).permit(*Article::ANALYSIS_PERCENT_ATTRIBUTES, :analysis_reasoning, :analysis_reasoning_fa)
  end

  def enqueue_analysis_for(articles, notice_label:, priority: 0)
    server, model = OllamaServer.pick_for_analysis
    return redirect_back(fallback_location: admin_articles_path, alert: "No Ollama servers with analysis or rewrite models configured.") unless server

    enqueued_count = 0
    articles.find_each do |article|
      Task.enqueue_analyze(article, server:, model:, priority:)
      enqueued_count += 1
    end
    redirect_back fallback_location: admin_articles_path,
                  notice: "Analysis task created for #{enqueued_count} #{notice_label} article(s) (#{server.name} / #{model})."
  end

  # The queue Task driving each rewrite/translation on the show page, keyed by
  # [target_type, target_id] so the view can show priority controls next to a
  # pending task. (One task per target; reruns reuse the same row.)
  # Every Task whose target is one of this article's rewrites/translations,
  # newest first — powers both the full Tasks list and the inline
  # pending-task controls on each rewrite/translation card.
  def queue_tasks_for_article
    Task.where(target_type: "Rewrite",     target_id: @rewrites.map(&:id))
        .or(Task.where(target_type: "Translation", target_id: @translations.map(&:id)))
        .or(Task.where(target_type: "Article",     target_id: @article.id))
        .order(created_at: :desc)
        .to_a
  end

  def sort_clause
    column    = SORT_COLUMNS[params[:sort]] || SORT_COLUMNS["created"]
    direction = params[:dir] == "asc" ? "asc" : "desc"
    order     = "#{column} #{direction}"
    order    += ", articles.created_at desc" unless column == SORT_COLUMNS["created"]
    Arel.sql(order)
  end
end
