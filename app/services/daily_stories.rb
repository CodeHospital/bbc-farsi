# The Persian stories of the site's story bar for a time range, grouped into
# its bubbles: stories already posted to Telegram first, then one bubble per
# feed (most recently updated first), each newest first.
module DailyStories
  Bubble = Data.define(:key, :name, :stories)

  module_function

  def bubbles(from, to)
    stories = published_between(from, to).sort_by { |story| -published_at(story).to_f }
    posted_ids = TelegramPost.posted.joins(:translation)
      .where(translations: { article_id: stories.map(&:article_id) })
      .distinct.pluck("translations.article_id").to_set
    posted, unposted = stories.partition { |story| posted_ids.include?(story.article_id) }

    bubbles = posted.any? ? [ Bubble.new(NewsHelper::POSTED_STORY_KEY, NewsHelper::UI_STRINGS["fa"][:posted_stories], posted) ] : []
    # group_by keeps first-seen order, so the feed with the newest story leads.
    bubbles + unposted.group_by { |story| story.article.feed }.map do |feed, feed_stories|
      Bubble.new(feed.id.to_s, bubble_name(feed), feed_stories)
    end
  end

  # Newest published translation of each article.
  def published_between(from, to)
    StoryPool.published_translations.joins(:article).merge(Article.not_archived)
      .where("COALESCE(articles.published_at, translations.created_at) >= ? AND " \
             "COALESCE(articles.published_at, translations.created_at) < ?", from, to)
      .includes(article: { feed: :publisher })
      .order(created_at: :desc)
      .to_a.uniq(&:article_id)
  end

  def published_at(story) = story.article.published_at || story.created_at

  # Persian publisher and feed names; a name with no Persian form stays English.
  def bubble_name(feed) = [ feed.publisher.name_in("fa"), feed.name_fa.presence || feed.name ].uniq.compact.join(" · ")
end
