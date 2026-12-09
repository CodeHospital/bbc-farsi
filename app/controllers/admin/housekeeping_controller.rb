# Admin maintenance actions (queue cleanup, etc.).
class Admin::HousekeepingController < Admin::BaseController
  before_action :require_admin!

  def show
    @pending_task_count = Task.pending.count
  end

  # Submit every pending task to llmondemand now instead of waiting for the
  # LlmTaskRecovery poller. See Task.resubmit_pending!.
  def resubmit_pending_tasks
    unless Llmarkt.enabled?
      return redirect_to(admin_housekeeping_path, alert: "llmondemand (llmarkt) is not configured — nothing can be submitted.")
    end

    submitted_count = Task.resubmit_pending!(older_than: 0.seconds)
    redirect_to admin_housekeeping_path, notice: "Submitted #{submitted_count} pending task(s) to llmondemand."
  end

  # Cancel every queued (pending) task. See Task.abort_pending!.
  def abort_pending_tasks
    count = Task.abort_pending!
    notice = count.zero? ? "No pending tasks to abort." : "Aborted #{count} pending task(s)."
    redirect_to admin_housekeeping_path, notice:
  end
end
