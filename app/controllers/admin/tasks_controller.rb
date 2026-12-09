class Admin::TasksController < Admin::BaseController
  include Pagy::Method

  before_action :set_task, only: %i[show retry cancel prioritize]

  SORT_COLUMNS = {
    "priority" => "tasks.priority",
    "kind"     => "tasks.kind",
    "status"   => "tasks.status",
    "attempts" => "tasks.attempts",
    "created"  => "tasks.created_at"
  }.freeze

  # Toggle filters on the Task Queue page (query param = column).
  FILTER_COLUMNS = %i[status kind model].freeze

  def index
    tasks = filtered_tasks.includes(:target).order(sort_clause)
    tasks = filter_by_article_text(tasks, params[:q]) if params[:q].present?

    @counts       = Task.group(:status).count
    @kind_counts  = Task.group(:kind).count
    # The task's own model (a request may also name another one, see
    # Task#apply_prompt_models). Most used first.
    @model_counts = Task.group(:model).count.sort_by { |model_name, task_count| [ -task_count, model_name ] }.to_h
    # Cross-filtered counts: each group's counts within the other active
    # filters. Nil when no other filter is active, so the badges fall back to
    # plain totals.
    @status_counts_in_kind = cross_filtered_counts(:status)
    @kind_counts_in_status = cross_filtered_counts(:kind)
    @model_counts_in_filters = cross_filtered_counts(:model)

    @pagy, @tasks = pagy(tasks)
  end

  def show; end

  def retry
    @task.retry!
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to admin_tasks_path, notice: "Task ##{@task.id} re-queued." }
    end
  end

  def cancel
    if @task.status == "pending"
      @task.fail!("Cancelled by admin")
      redirect_back fallback_location: admin_tasks_path, notice: "Task ##{@task.id} cancelled."
    else
      redirect_back fallback_location: admin_tasks_path, alert: "Only pending tasks can be cancelled."
    end
  end

  def prioritize
    @task.reprioritize!(params[:direction])
    redirect_back fallback_location: admin_tasks_path,
                  notice: "Task ##{@task.id} priority is now #{@task.priority}."
  end

  # Change priority for many tasks at once. Either step every selected task
  # up/down (`direction`) or set them all to an exact value (`priority`). Goes
  # through Task#reprioritize! / LlmarktSubmitter so each change is mirrored
  # onto llmarkt's own job priority (best-effort) where applicable.
  def bulk_prioritize
    task_ids = Array(params[:task_ids]).reject(&:blank?)
    return redirect_back(fallback_location: admin_tasks_path, alert: "Select at least one task.") if task_ids.empty?

    tasks = Task.where(id: task_ids)
    if params[:direction].present?
      tasks.find_each { |task| task.reprioritize!(params[:direction]) }
      notice = "#{params[:direction] == 'down' ? 'Lowered' : 'Raised'} priority of #{task_ids.size} task(s)."
    elsif params[:priority].present?
      target_priority = params[:priority].to_i
      tasks.find_each do |task|
        delta = target_priority - task.priority
        task.update!(priority: target_priority)
        LlmarktSubmitter.update_priority(task, delta)
      end
      notice = "Set priority of #{task_ids.size} task(s) to #{target_priority}."
    else
      return redirect_back(fallback_location: admin_tasks_path, alert: "Choose a bulk priority action.")
    end

    redirect_back fallback_location: admin_tasks_path, notice:
  end

  private

  def set_task = @task = Task.includes(:target).find(params[:id])

  def active_filters(except: nil)
    FILTER_COLUMNS.excluding(except).index_with { |column| params[column].presence }.compact
  end

  def filtered_tasks(except: nil) = Task.where(active_filters(except:))

  # { value => count } of `column` within the other active filters, or nil
  # when none of them is active.
  def cross_filtered_counts(column)
    return if active_filters(except: column).empty?

    filtered_tasks(except: column).group(column).count
  end

  # Default: priority DESC (highest first), tiebroken by newest.
  # Any explicit sort param overrides, with priority as a secondary tiebreaker.
  def sort_clause
    column    = SORT_COLUMNS[params[:sort]]
    direction = params[:dir] == "asc" ? "asc" : "desc"
    if column.nil?
      Arel.sql("tasks.created_at desc")
    elsif column == SORT_COLUMNS["priority"]
      Arel.sql("tasks.priority #{direction}, tasks.created_at desc")
    else
      Arel.sql("#{column} #{direction}, tasks.priority desc")
    end
  end

  # Filter tasks whose target's article matches the free-text query. `target` is
  # polymorphic (Rewrite, Translation, or the Article itself for `analyze`),
  # so resolve matching article ids first, then the rewrite/translation ids
  # that point at them.
  def filter_by_article_text(tasks, query)
    article_ids     = Article.where("LOWER(title) LIKE LOWER(:q) OR LOWER(description) LIKE LOWER(:q)", q: "%#{query}%").pluck(:id)
    rewrite_ids     = Rewrite.where(article_id: article_ids).pluck(:id)
    translation_ids = Translation.where(article_id: article_ids).pluck(:id)

    tasks.where(
      "(tasks.target_type = 'Rewrite'     AND tasks.target_id IN (:rewrites)) OR " \
      "(tasks.target_type = 'Translation' AND tasks.target_id IN (:translations)) OR " \
      "(tasks.target_type = 'Article'     AND tasks.target_id IN (:articles))",
      rewrites: rewrite_ids, translations: translation_ids, articles: article_ids
    )
  end
end
