# Chooses which stories are "featured" on the public homepage: high-impact
# categories first, then newest. (An AI selection via a `feature` prompt
# existed but was never scheduled; it was removed on 2026-12-09.)
class FeaturedSelector
  DEFAULT_LIMIT = 3

  # Lower rank = more likely to be featured.
  CATEGORY_RANK = { "top" => 0, "world" => 1, "business" => 2, "uk" => 3,
                    "technology" => 4, "science" => 5, "health" => 6 }.freeze

  # Returns [featured_stories, remaining_stories]. `stories` are Translations.
  def self.select(stories, limit: DEFAULT_LIMIT)
    featured = stories.sort_by { |translation|
      [ CATEGORY_RANK.fetch(translation.article.feed&.category, 99),
        -(translation.article.published_at || translation.created_at).to_i ]
    }.first(limit)
    [ featured, stories - featured ]
  end
end
