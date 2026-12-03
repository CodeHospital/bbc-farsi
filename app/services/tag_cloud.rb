# The most used tags of an edition, for the public tag cloud page. Counts cover
# the stories readers can open in that edition. Feed tags ("BBC News · World")
# are left out: they are on every story and would drown the topics.
class TagCloud
  MAX_TAGS = 100
  LEVELS = 5
  CACHE_EXPIRY = 10.minutes

  Entry = Data.define(:id, :name, :seo_param, :count, :level)

  # `article_ids` is a set of the edition's published articles.
  def self.entries(article_ids, language:)
    rows = Rails.cache.fetch("tag_cloud/v1/#{language}", expires_in: CACHE_EXPIRY) { rows_for(article_ids, language) }
    rows.map { |row| Entry.new(**row) }
  end

  def self.rows_for(article_ids, language)
    feed_tag_ids = Feed.where.not(tag_id: nil).pluck(:tag_id).to_set
    counts = ArticleTag.pluck(:article_id, :tag_id)
      .filter_map { |article_id, tag_id| tag_id if article_ids.include?(article_id) && !feed_tag_ids.include?(tag_id) }
      .tally
    named_ids = Tag.where.not("name_#{language}" => nil).pluck(:id).to_set
    top_counts = counts.select { |tag_id, _| named_ids.include?(tag_id) }
      .sort_by { |tag_id, count| [ -count, tag_id ] }.first(MAX_TAGS).to_h

    tags = Tag.where(id: top_counts.keys).to_a.sort_by { |tag| tag.name_for(language).downcase }
    low, high = top_counts.values.minmax
    tags.map do |tag|
      count = top_counts[tag.id]
      { id: tag.id, name: tag.name_for(language), seo_param: tag.seo_param, count:, level: level(count, low, high) }
    end
  end

  # 1 (rarest) to LEVELS (most used), on a log scale so one huge tag doesn't
  # make all the others look the same.
  def self.level(count, low, high)
    return 1 if high == low

    1 + ((Math.log(count) - Math.log(low)) / (Math.log(high) - Math.log(low)) * (LEVELS - 1)).round
  end

  private_class_method :rows_for, :level
end
