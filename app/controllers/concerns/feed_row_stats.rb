# The per-feed numbers a feed row shows (articles, newest article, posted
# share), each as one grouped query instead of a count per row. Used by the
# feed list, a publisher's page and the single-row Turbo Stream updates.
module FeedRowStats
  private

  # `feed_ids` limits the queries to some feeds; nil means all.
  def load_row_stats(feed_ids = nil)
    articles = feed_ids ? Article.where(feed_id: feed_ids) : Article.all
    @telegram_posts_counts_by_feed_id = telegram_posts_counts_by_feed_id(feed_ids)
    @articles_counts_by_feed_id       = articles.group(:feed_id).count
    @latest_article_at_by_feed_id     = articles.group(:feed_id).maximum(:published_at)
  end

  # Counts distinct posted *articles*, so a story sent to several channels
  # counts once and "Posted %" stays <= 100%.
  def telegram_posts_counts_by_feed_id(feed_ids = nil)
    posts = TelegramPost.posted.joins(translation: :article)
    posts = posts.where(articles: { feed_id: feed_ids }) if feed_ids
    posts.group("articles.feed_id").distinct.count("articles.id")
  end
end
