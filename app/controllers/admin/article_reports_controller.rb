# Review queue for anonymous reader reports.
class Admin::ArticleReportsController < Admin::BaseController
  include Pagy::Method

  before_action :require_edit_reviewer!

  def index
    @status_counts = ArticleReport.group(:status).count
    @status = ArticleReport::STATUSES.include?(params[:status]) ? params[:status] : "open"
    @pagy, @reports = pagy(ArticleReport.where(status: @status).includes(:article, :reviewer).order(created_at: :desc, id: :desc))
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
