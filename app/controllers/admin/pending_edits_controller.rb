# Review queue for edits made by editors flagged `requires_edit_approval`.
# Reviewers (admins + unrestricted editors) see everyone's edits and can
# approve/reject them; restricted editors see only their own and can
# withdraw them while still pending.
class Admin::PendingEditsController < Admin::BaseController
  include Pagy::Method
  include SortableList

  before_action :set_pending_edit, only: %i[show approve reject destroy]
  before_action :require_edit_reviewer!, only: %i[approve reject]

  def index
    base = visible_pending_edits
    @status_counts = base.group(:status).count
    @status        = PendingEdit::STATUSES.include?(params[:status]) ? params[:status] : "pending"

    pending_edits = base.where(status: @status).includes(:author, :reviewer, :editable)
    time = @status == "pending" ? "pending_edits.updated_at" : "pending_edits.created_at"
    columns = { "record" => "pending_edits.editable_type", "author" => "LOWER(COALESCE(authors.username, ''))", "time" => time,
                "reviewer" => "LOWER(COALESCE(reviewers.username, ''))", "reviewed" => "pending_edits.reviewed_at" }
    default = @status == "pending" ? "time" : "reviewed"
    pending_edits = pending_edits
      .joins("LEFT JOIN users authors ON authors.id = pending_edits.author_id")
      .joins("LEFT JOIN users reviewers ON reviewers.id = pending_edits.reviewer_id")
      .order(sort_order(columns, default:, tiebreak: "pending_edits.id DESC"))
    @pagy, @pending_edits = pagy(pending_edits)
  end

  def show
    @other_pending_edits = PendingEdit.pending.where(editable: @pending_edit.editable)
                                      .where.not(id: @pending_edit.id).includes(:author).latest_first
  end

  def approve
    @pending_edit.approve!(reviewer: current_user, note: params[:review_note])
    redirect_to approved_edit_path, notice: "Edit approved and published."
  rescue PendingEdit::NotPending, ActiveRecord::RecordInvalid => error
    redirect_to admin_pending_edit_path(@pending_edit), alert: "Not approved: #{error.message}"
  end

  def reject
    @pending_edit.reject!(reviewer: current_user, note: params[:review_note])
    redirect_to next_review_path, notice: "Edit rejected."
  rescue PendingEdit::NotPending => error
    redirect_to admin_pending_edit_path(@pending_edit), alert: error.message
  end

  # Authors withdraw their own still-pending proposal.
  def destroy
    unless @pending_edit.pending? && @pending_edit.author_id == current_user.id
      return redirect_to admin_pending_edit_path(@pending_edit), alert: "Only the author can withdraw a pending edit."
    end

    @pending_edit.destroy!
    redirect_to admin_pending_edits_path, notice: "Edit withdrawn."
  end

  private

  def visible_pending_edits
    current_user.can_review_edits? ? PendingEdit.all : PendingEdit.where(author: current_user)
  end

  def set_pending_edit = @pending_edit = visible_pending_edits.find(params[:id])

  # An approved translation is ready to post, so show it (with its posting
  # buttons). Other approvals continue through the review queue.
  def approved_edit_path
    editable = @pending_edit.editable
    editable.is_a?(Translation) ? admin_translation_path(editable) : next_review_path
  end

  # After a decision, jump straight to the latest remaining pending edit so a
  # reviewer can work through the queue; back to the list when it's empty.
  def next_review_path
    next_pending_edit = PendingEdit.pending.latest_first.first
    next_pending_edit ? admin_pending_edit_path(next_pending_edit) : admin_pending_edits_path
  end
end
