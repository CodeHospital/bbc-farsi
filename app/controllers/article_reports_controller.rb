# POST /report/:article_id — an anonymous reader report (see ReportGuard).
# Accepts POST only, so crawlers following links never reach it.
class ArticleReportsController < ApplicationController
  # The signed, single-use token replaces the session-based CSRF token, so
  # reporting needs no cookie.
  skip_forgery_protection

  def create
    response.set_header("Cache-Control", "no-store")
    article = Article.not_archived.find_by(id: params[:article_id])
    return head(:not_found) unless article

    guard = ReportGuard.new(article:, visitor_ip: VisitorIp.for(request))
    return head(:too_many_requests) unless guard.attempt_allowed?
    # Honeypot: readers never see this field. Look successful to the bot.
    return head(:created) if params[:website].present?

    report = ArticleReport.new(article:, reason: text(:reason), details: text(:details),
                               edition: text(:edition) == "en" ? "en" : "fa")
    return head(:unprocessable_entity) unless report.valid? && guard.human?(text(:token), text(:solution))
    return head(:too_many_requests) unless guard.capacity_left?

    # A repeat, or an article editors already know about: thank, don't store.
    report.save! unless guard.already_reported? || ArticleReport.full_for?(article)
    head :created
  end

  private

  def text(name) = params[name].is_a?(String) ? params[name].scrub("").delete("\0") : ""
end
