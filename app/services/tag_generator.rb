# Stores and reads an article's topic tags: bilingual Tag rows linked to the
# article (ArticleTag), where admins/editors can edit them. The AI tags come
# from the `analyze` task (ArticleAnalyzer.apply → `attach`); each article
# also starts with its feed's tag (Feed#default_tag).
class TagGenerator
  # Most AI tags attached from one analysis.
  MAX_TAGS = 6
  # Cache key prefix of the pre-database tags (see `import_cached_tags!`).
  LEGACY_CACHE_PREFIX = "article_tags".freeze

  # Parses one "فارسی | English" item (or a single name, filed under the
  # language its script belongs to) into `{ name_fa:, name_en: }`.
  def self.parse_item(item)
    names = item.split("|").map { |name| clean_name(name) }.compact
    return if names.empty?

    persian_name = names.find { |name| name.match?(Tag::PERSIAN_SCRIPT) }
    english_name = names.find { |name| !name.match?(Tag::PERSIAN_SCRIPT) }
    { name_fa: persian_name, name_en: english_name }
  end

  def self.clean_name(name) = name.to_s.strip.delete_prefix("#").squish.presence

  # `tag_pairs` are `{ name_fa:, name_en: }` hashes (or raw "fa | en" strings).
  # Links the tags to the article. Only adds: tags already on the article
  # (e.g. set by an editor) are kept.
  def self.attach(article, tag_pairs)
    Array(tag_pairs).each do |pair|
      pair = pair.is_a?(String) ? parse_item(pair) : pair.to_h.symbolize_keys.slice(:name_fa, :name_en)
      next unless pair

      tag = Tag.resolve(**pair)
      article.article_tags.find_or_create_by!(tag:) if tag
    end
  end

  # The article's tags in a portal edition's language ("fa"/"en"), skipping
  # tags not yet translated into it.
  def self.tags_for(article, language: "fa")
    tag_records_for(article, language:).map { |tag| tag.name_for(language) }
  end

  # The Tag records behind `tags_for` (same order and filter), for linking.
  def self.tag_records_for(article, language: "fa")
    article.ordered_tags.select { |tag| tag.name_for(language) }
  end

  # `tag_records_for` for many articles in one query, for lists:
  # { article_id => [Tag, …] } in attachment order, only tags named in
  # `language`. Articles without such tags are absent from the hash.
  def self.tag_records_by_article(article_ids, language: "fa")
    ArticleTag.where(article_id: article_ids).includes(:tag).order(:id)
      .group_by(&:article_id)
      .transform_values { |article_tags| article_tags.map(&:tag).select { |tag| tag.name_for(language) } }
  end

  # One-off: attach each feed's tag to the articles created before feed tags
  # existed (new articles get it on create). Returns the number of articles
  # that gained it. Run via `bin/rails bbc:backfill_feed_tags`.
  def self.backfill_feed_tags!
    backfilled_count = 0
    Feed.find_each do |feed|
      feed_tag = feed.default_tag or next
      feed.articles.where.not(id: feed_tag.article_tags.select(:article_id)).find_each do |article|
        article.article_tags.create!(tag: feed_tag)
        backfilled_count += 1
      end
    end
    backfilled_count
  end

  # One-off move of tags generated before tags were stored in the database
  # (Persian-only lists cached under "article_tags/<article id>"). Returns the
  # number of articles imported. Run via `bin/rails bbc:import_cached_tags`.
  def self.import_cached_tags!
    imported_count = 0
    Article.where(tags_generated_at: nil).find_each do |article|
      cached_names = Rails.cache.read("#{LEGACY_CACHE_PREFIX}/#{article.id}")
      next if cached_names.nil?

      Article.transaction do
        attach(article, Array(cached_names).filter_map { |name| parse_item(name.to_s) })
        article.update!(tags_generated_at: Time.current)
      end
      imported_count += 1
    end
    imported_count
  end
end
