module ArticleReportsHelper
  # Sidebar badge. Memoized per request.
  def open_article_report_count
    @open_article_report_count ||= current_user&.can_review_edits? ? ArticleReport.open.count : 0
  end
end
