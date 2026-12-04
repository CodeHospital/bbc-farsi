# The links at the end of a channel post, each on its own line: our short link first
# (apps preview the first link), then the original news source without its
# tracking parameters.
#
# The short link is left out when the story isn't on the Persian site, so a
# post never carries a dead link.
module PostLinks
  module_function

  def for(translation) = [ short_url(translation), source_url(translation) ].compact.join("\n\n")

  def source_url(translation) = translation.article.url.to_s.split("?").first

  def short_url(translation)
    article = translation.article
    return if article.id.nil? || article.archived?
    return unless StoryPool.published_translations.exists?(article_id: article.id)

    ShortLink.url(article.id, "fa")
  end
end
