# Review queue for anonymous reader reports.
class Admin::ArticleReportsController < Admin::BaseController
  include Pagy::Method

  before_action :require_edit_reviewer!

  include SortableList

  SORT_COLUMNS = {
    "article" => "articles.title", "reason" => "article_reports.reason",
    "edition" => "article_reports.edition", "reported" => "article_reports.created_at"
  }.freeze

  def index
    @status_counts = ArticleReport.group(:status).count
    @status = ArticleReport::STATUSES.include?(params[:status]) ? params[:status] : "open"
    @pagy, @reports = pagy(ArticleReport.where(status: @status).eager_load(:article).includes(:reviewer)
      .order(sort_order(SORT_COLUMNS, default: "reported", tiebreak: "article_reports.id DESC")))
  end

  def update
    report = ArticleReport.find(params[:id])
    unless ArticleReport::STATUSES.include?(params[:status])
      return redirect_back fallback_location: admin_article_reports_path, alert: "Unknown status."
    end

    report.review!(params[:status], reviewer: current_user)
    redirect_back fallback_location: admin_article_reports_path, notice: "Report marked #{report.status}."
  end
end
