# A unit of LLM work persisted in a database-backed queue.
#
# Every task is run on llmondemand (llmarkt): it is submitted as soon as it is
# created (LlmarktSubmitter) and completed by its webhook callback
# (Api::LlmCallbacksController). A task that could not be submitted, or whose
# job went stale, stays `pending` and is resubmitted (see `resubmit_pending!`).
# Each request's model comes from its Prompt (see Prompt.model_for).
#
# Each task drives an already-created target record (a Rewrite or a Translation)
# through the pending -> claimed -> completed/failed lifecycle.
class Task < ApplicationRecord
  belongs_to :target, polymorphic: true
  has_many :prompt_version_usages, dependent: :destroy
  has_many :prompt_versions, through: :prompt_version_usages

  KINDS    = %w[analyze rewrite translate refine].freeze
  STATUSES = %w[pending claimed completed failed].freeze

  # Kinds whose target's pipeline `status` is never driven by the task
  # lifecycle. `analyze` targets an Article and records its own progress in
  # article.analysis_status instead (see ArticleAnalyzer).
  READ_ONLY_TARGET_KINDS = %w[analyze].freeze

  # The timeout llmarkt is told to enforce on a job it's running for us (see
  # LlmarktSubmitter#submit_request). STALE_AFTER (below) must stay
  # comfortably above this: a claimed task that's still a legitimately
  # in-flight llmarkt job must never be resubmitted as a second job, since
  # the two jobs' webhooks would then race (plan2.md C-4).
  LLMARKT_JOB_TIMEOUT = 20.minutes

  # A claimed task whose llmarkt job hasn't reported back within this window is
  # presumed lost; the task is resubmitted (see `reclaim_stale!`).
  # Kept above LLMARKT_JOB_TIMEOUT plus slack for webhook delivery/network
  # latency (see the comment on that constant).
  STALE_AFTER = LLMARKT_JOB_TIMEOUT + 10.minutes

  validates :kind,     inclusion: { in: KINDS }
  validates :status,   inclusion: { in: STATUSES }
  validates :model,    presence: true
  validates :priority, numericality: { only_integer: true }

  # Each request built by the *Rewriter/*Translator/*Refiner/*Generator/*Selector
  # services carries a `prompt_version_id` for the Prompt it was built from
  # (see Prompt.current_version). Record that link so the Task — and the
  # target it produces — can always show which prompt version created it.
  after_create :record_prompt_version_usages

  # Each Prompt names its model (admin setting, see Prompt#llm_model). Each
  # request built from such a prompt carries a "model" that llmarkt uses for
  # that request only; the task's own model becomes the first request's
  # model, so the target's llm_model matches what actually runs first.
  # Set `use_prompt_models: false` to keep the model the caller picked on
  # purpose (the admin's side-by-side comparison runs).
  attribute :use_prompt_models, :boolean, default: true
  before_validation :apply_prompt_models, on: :create, if: :use_prompt_models
  after_create :sync_target_llm_model

  # As soon as a task is enqueued, submit it to the llmarkt grid (which calls
  # back via webhook). If llmarkt is disabled or submission fails, the task
  # stays `pending` until `resubmit_pending!` tries again. Runs after commit
  # so the target and requests are persisted.
  after_create_commit :submit_to_llmarkt

  scope :pending, -> { where(status: "pending") }

  # Highest priority first, then oldest first — the order pending tasks are resubmitted in.
  scope :by_priority, -> { order(priority: :desc, created_at: :asc) }

  # Claimed tasks that have been in flight longer than STALE_AFTER.
  scope :stale, -> { where(status: "claimed").where(claimed_at: ..STALE_AFTER.ago) }

  # ── Enqueue (called by admin controllers / FeedIngestor) ──────────────────
  #
  # `model:` defaults to the stage's prompt model (Prompt.model_for); with
  # none set these raise Prompt::ModelMissing before creating anything. Pass
  # `model:` with `use_prompt_models: false` to run on exactly that model
  # (the admin's side-by-side comparison runs).

  def self.enqueue_rewrite(article, model: nil, chain_translate: true, use_prompt_models: true)
    model ||= Prompt.model_for!(:rewrite)
    rewrite = article.rewrites.create!(llm_model: model, status: "pending")
    create!(
      priority: 0,
      kind: "rewrite", target: rewrite, model:,
      requests: ArticleRewriter.requests(article), chain_translate:, use_prompt_models:
    )
  end

  def self.enqueue_translate(rewrite, model: nil, chain_refine: true, use_prompt_models: true)
    model ||= Prompt.model_for!(:translate)
    translation = rewrite.article.translations.create!(
      rewrite:, llm_model: model, prompt_name: "prompt", status: "pending"
    )
    create!(
      priority: 1,
      kind: "translate", target: translation, model:,
      requests: ArticleTranslator.requests(rewrite), chain_refine:, use_prompt_models:
    )
  end

  def self.enqueue_refine(source_translation, chain_autopost: true)
    model = Prompt.model_for!(:refine)
    new_translation = source_translation.article.translations.create!(
      rewrite: source_translation.rewrite, llm_model: model,
      prompt_name: "refine", status: "pending"
    )
    create!(
      priority: 2,
      kind: "refine", target: new_translation, model:,
      requests: TranslationRefiner.requests(source_translation), chain_autopost:
    )
  end

  # Enqueue an AI bias/fact analysis of the ORIGINAL article. Runs in
  # parallel with the rewrite (nothing waits for it); the result is written
  # onto the article's analysis columns when the task completes.
  # `priority:` lets bulk reanalysis queue behind the live pipeline.
  def self.enqueue_analyze(article, priority: 0)
    task = create!(
      priority:,
      kind: "analyze", target: article, model: Prompt.model_for!(:analyze),
      requests: ArticleAnalyzer.requests(article)
    )
    article.update_columns(analysis_status: "pending", updated_at: Time.current)
    task
  end

  # ── Recovery: resubmit lost or unsubmitted work to llmarkt ────────────────

  # Resubmit claimed tasks whose llmarkt job hasn't called back within
  # STALE_AFTER. A late webhook for the old job is ignored (its job id no
  # longer matches). Run by the
  # LlmTaskRecovery poller and `bin/rails bbc:reclaim_stale`. Returns the number
  # of tasks resubmitted.
  def self.reclaim_stale!
    stale.to_a.each(&:resubmit!).size
  end

  # Submit every pending task (one whose submission failed, or that was
  # created while llmarkt was unreachable), highest priority first. Run by the
  # LlmTaskRecovery poller, `bin/rails bbc:resubmit_pending` and the
  # Housekeeping page. Returns the
  # number of tasks llmarkt accepted.
  def self.resubmit_pending!(older_than: RESUBMIT_PENDING_AFTER)
    pending.where(created_at: ..older_than.ago).by_priority.to_a
           .count { |task| LlmarktSubmitter.submit_task(task) }
  end

  # Pending tasks younger than this are left alone by the recovery poller:
  # their own after-commit submission may still be in flight.
  RESUBMIT_PENDING_AFTER = 2.minutes

  # Admin house-keeping: cancel every queued (pending) task. Non-destructive and
  # reversible — tasks are marked "failed" with an "Aborted by admin" note (so
  # they can be re-queued from the Tasks page) and their work-producing targets
  # (rewrite/translate/refine) are stopped; analyzed articles are marked
  # failed. Returns the number of tasks aborted.
  ABORT_MESSAGE = "Aborted by admin".freeze

  def self.abort_pending!
    pending_tasks = pending
    count = pending_tasks.count
    return 0 if count.zero?

    target_owning = pending_tasks.where.not(kind: READ_ONLY_TARGET_KINDS)
    { "Rewrite" => Rewrite, "Translation" => Translation }.each do |type_name, klass|
      target_ids = target_owning.where(target_type: type_name).pluck(:target_id)
      klass.where(id: target_ids)
           .update_all(status: "error", error_message: ABORT_MESSAGE, updated_at: Time.current)
    end

    analyzed_article_ids = pending_tasks.where(kind: "analyze").pluck(:target_id)
    Article.where(id: analyzed_article_ids).update_all(analysis_status: "failed", updated_at: Time.current)

    pending_tasks.update_all(status: "failed", error_message: ABORT_MESSAGE, updated_at: Time.current)
    count
  end

  # ── Admin bulk changes (Task Queue "Bulk change", see Admin::TasksController) ──
  #
  # Both work on a scope (the queue's current filters) and never touch a
  # completed task: its result is already written. Neither calls llmondemand:
  # tasks put back to `pending` are submitted by the LlmTaskRecovery poller
  # (or Housekeeping → "Resubmit pending tasks now").

  BULK_STATUSES       = %w[pending failed].freeze
  BULK_CANCEL_MESSAGE = "Cancelled by admin (bulk change)".freeze
  # external_job_id of a task cancelled while its job was running: any late
  # webhook for that job then no longer matches and is ignored (see
  # LlmarktSubmitter.stale_job?), and a retry starts a new job.
  CANCELLED_JOB_ID    = "cancelled".freeze

  # Run every unfinished task in `scope` on `new_model` (every request, not
  # just the task's first). A task whose job is running is started over on the
  # new model; a failed one starts a new job on its next retry. Returns the
  # number of tasks changed.
  def self.bulk_change_model!(scope, new_model)
    new_model = new_model.to_s.strip
    raise ArgumentError, "model can't be blank" if new_model.blank?

    scope.where.not(status: "completed").find_each.count do |task|
      task.change_model!(new_model)
      true
    end
  end

  # "pending": put failed or running tasks back in the queue (a running job is
  # abandoned). "failed": cancel pending or running tasks. Returns the number
  # of tasks changed.
  def self.bulk_change_status!(scope, new_status)
    case new_status.to_s
    when "pending"
      scope.where(status: %w[failed claimed]).find_each.count do |task|
        task.requeue!
        true
      end
    when "failed"
      scope.where(status: %w[pending claimed]).find_each.count do |task|
        task.fail!(BULK_CANCEL_MESSAGE)
        task.update_columns(external_job_id: CANCELLED_JOB_ID) if task.external_job_id.present?
        true
      end
    else
      raise ArgumentError, "status must be one of #{BULK_STATUSES.join(', ')}"
    end
  end

  def change_model!(new_model)
    transaction do
      updated_requests = Array(requests).map { |request| request.to_h.stringify_keys.merge("model" => new_model) }
      job_id = status == "failed" ? nil : external_job_id
      update!(model: new_model, requests: updated_requests, external_job_id: job_id)
      sync_target_llm_model
    end
    requeue! if status == "claimed"
  end

  def mark_claimed!
    update!(status: "claimed", claimed_at: Time.current, attempts: attempts + 1, error_message: nil)
    return if READ_ONLY_TARGET_KINDS.include?(kind) # don't touch the (read-only) target

    target.update!(status: "running", error_message: nil)
    case kind
    when "rewrite"   then target.article.update!(status: "rewriting")
    when "translate" then target.article.update!(status: "translating")
    end
    broadcast_article_refresh
  end

  def completed? = status == "completed"

  # The article this task works on, whatever its target type (an `analyze`
  # task targets the Article itself; every other kind targets a record that
  # belongs to one).
  def article
    target.is_a?(Article) ? target : target&.article
  end

  # ── Results (from the llmarkt webhook) ────────────────────────────────────

  # Idempotent (H-5/C-4): a duplicate or out-of-order webhook
  # for an already-completed task is a no-op instead of re-running chains
  # (which would enqueue a second translate/refine task and a second Telegram
  # notification). All target/article/task state writes happen inside one
  # transaction, and the task is marked "completed" before any side-effect
  # chain runs, so a chain failure can never be mistaken for the primary
  # result failing (see the rescue in Api::TasksController#complete, which
  # would otherwise flip an already-completed target to "error").
  def complete!(responses)
    return if completed?

    self.responses = responses

    transaction do
      case kind
      when "rewrite"
        target.update!(ArticleRewriter.process(responses).merge(status: "completed"))
        target.activate!
        target.article.update!(status: "rewritten")
      when "translate"
        target.update!(ArticleTranslator.process(responses).merge(status: "completed"))
        target.activate!
        target.article.update!(status: "translated")
      when "refine"
        target.update!(TranslationRefiner.process(responses).merge(status: "completed"))
        target.activate!
      when "analyze"
        ArticleAnalyzer.apply(target, responses)
      end

      update!(status: "completed", completed_at: Time.current)
    end

    case kind
    when "rewrite"  then chain_translate!
    when "translate" then chain_refine!
    when "refine"
      chain_autopost!
      notify_admin_bot!
    end

    broadcast_article_refresh
  end

  # A late failure (e.g. a timeout webhook for an old job that arrives after
  # the resubmitted job already completed the task) must never clobber a
  # completed result (C-4).
  def fail!(message)
    return if completed?

    if READ_ONLY_TARGET_KINDS.include?(kind)
      target.update!(analysis_status: "failed") if kind == "analyze"
      update!(status: "failed", error_message: message.to_s)
      broadcast_article_refresh if kind == "analyze"
      return
    end

    target.update!(status: "error", error_message: message.to_s)
    target.article&.update!(status: "error")
    update!(status: "failed", error_message: message.to_s)
    broadcast_article_refresh
  end

  # Admin queue ordering. "up" is claimed sooner (higher number). Mirrored onto
  # llmarkt's own job priority (best-effort) when this task was submitted there.
  def reprioritize!(direction)
    step = { "up" => 1, "down" => -1 }.fetch(direction.to_s, 0)
    update!(priority: priority + step)
    LlmarktSubmitter.update_priority(self, step)
  end

  # Retry a failed task. Prefers requeuing the same job in place on llmarkt
  # (job_id unchanged, responses already recorded for earlier steps in the
  # chain are kept) when the task was submitted there; otherwise submits it
  # again as a new job.
  def retry!
    return resubmit! unless LlmarktSubmitter.retry_task(self)

    mark_claimed!
  end

  # Start the task over as a new llmarkt job. If submission fails it stays
  # `pending` for `resubmit_pending!`.
  def resubmit!
    requeue!
    LlmarktSubmitter.submit_task(self)
  end

  # Reset a failed/stuck task to `pending`. Clears external_job_id (C-4): any
  # in-flight llmarkt job for it is no longer this task's job — priority/retry
  # mirroring must not target it, and a late webhook for it must be
  # recognized as stale (see LlmarktSubmitter.handle_callback/handle_failure).
  # LlmarktSubmitter.submit_task calls this to roll back a failed submission,
  # so it must not submit anything itself (see #resubmit!).
  def requeue!
    if kind == "analyze"
      target.update!(analysis_status: "pending")
    elsif !READ_ONLY_TARGET_KINDS.include?(kind)
      target.update!(status: "pending", error_message: nil)
    end
    update!(status: "pending", claimed_at: nil, completed_at: nil,
            error_message: nil, responses: nil, external_job_id: nil)
  end

  private

  def apply_prompt_models
    request_list = Array(requests)
    version_ids  = request_list.filter_map { |request| request["prompt_version_id"] || request[:prompt_version_id] }
    overrides    = Prompt.model_overrides_for_versions(version_ids)
    return if overrides.empty?

    self.requests = request_list.map do |request|
      request = request.to_h.stringify_keys
      override = overrides[request["prompt_version_id"]]
      override ? request.merge("model" => override) : request
    end
    first_request_model = requests.first["model"]
    self.model = first_request_model if first_request_model.present?
  end

  # Rewrite/Translation targets record the model they were made with; keep it
  # in step when a prompt override changed the task's model.
  def sync_target_llm_model
    return if READ_ONLY_TARGET_KINDS.include?(kind)
    return unless target.respond_to?(:llm_model) && target.llm_model != model

    target.update_columns(llm_model: model)
  end

  def record_prompt_version_usages
    Array(requests).each do |request|
      version_id = request["prompt_version_id"] || request[:prompt_version_id]
      next unless version_id

      key = request["key"] || request[:key]
      prompt_version_usages.create!(prompt_version_id: version_id, request_key: key)
    end
  end

  # Hand the freshly-created task to the llmarkt grid. No-op when llmarkt is not
  # configured (LlmarktSubmitter.submit_task returns false and the task is left
  # pending). Errors never bubble up into enqueue.
  def submit_to_llmarkt
    LlmarktSubmitter.submit_task(self)
  rescue StandardError => e
    Rails.logger.error("Task#submit_to_llmarkt task=#{id}: #{e.class}: #{e.message}")
    Sentry.capture_exception(e)
  end

  # Runs after the primary result is already committed as "completed" (H-5),
  # so a failure here must never look like the rewrite/translate itself
  # failed — log and move on instead of raising.
  def chain_translate!
    return unless chain_translate

    Task.enqueue_translate(target) if Prompt.model_for(:translate)
  rescue StandardError => e
    Rails.logger.error "Chain translate after task #{id} failed: #{e.message}"
    Sentry.capture_exception(e)
  end

  def chain_refine!
    return unless chain_refine

    Task.enqueue_refine(target) if Prompt.model_for(:refine)
  rescue StandardError => e
    Rails.logger.error "Chain refine after task #{id} failed: #{e.message}"
    Sentry.capture_exception(e)
  end

  def chain_autopost!
    return unless chain_autopost

    Autoposter.post_translation(target)
  rescue StandardError => e
    Rails.logger.error "Autopost after task #{id} failed: #{e.message}"
    Sentry.capture_exception(e)
  end

  # DM an admin/editor via the Telegram admin bot with rewrite/retranslate/
  # refine/publish/manual-edit buttons. Only fired once a translation has been
  # through the "refine" (smart-edit) pass — a freshly machine-translated
  # draft is not yet worth interrupting an editor for. No-op when
  # TelegramAdminBot isn't configured (see TelegramAdminNotifier.notify).
  def notify_admin_bot!
    TelegramAdminNotifier.notify(target)
  rescue StandardError => e
    Rails.logger.error "Admin bot notify after task #{id} failed: #{e.message}"
    Sentry.capture_exception(e)
  end

  def broadcast_article_refresh
    return unless article

    Turbo::StreamsChannel.broadcast_refresh_to("article_#{article.id}_tasks")
  rescue StandardError => e
    Rails.logger.error "ActionCable broadcast failed for task #{id}: #{e.message}"
    Sentry.capture_exception(e)
  end
end
