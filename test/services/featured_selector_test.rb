require "test_helper"

class FeaturedSelectorTest < ActiveSupport::TestCase
  def story(category:, title: "x", published_at: Time.current)
    feed = create_feed(category:)
    article = create_article(feed:, attrs: { published_at: })
    create_translation(rewrite: create_rewrite(article:), attrs: { translated_title: title })
  end

  test "select prefers high-impact categories" do
    health = story(category: "health", title: "سلامت")
    top    = story(category: "top", title: "مهم")

    featured, rest = FeaturedSelector.select([ health, top ], limit: 1)

    assert_equal [ top ], featured
    assert_equal [ health ], rest
  end
end
