require "test_helper"

class TagGeneratorTest < ActiveSupport::TestCase
  test "parse_item splits a Persian | English pair and files single names by their script" do
    assert_equal({ name_fa: "تحریم", name_en: "Sanctions" }, TagGenerator.parse_item("#تحریم|Sanctions "))
    assert_equal({ name_fa: "ایران", name_en: nil }, TagGenerator.parse_item("ایران"))
    assert_equal({ name_fa: nil, name_en: "Oil" }, TagGenerator.parse_item("Oil"))
    assert_nil TagGenerator.parse_item(" | ")
  end

  test "attach links bilingual tags to the article after its feed's tag" do
    article = create_article(feed: create_feed(name: "World", name_fa: "جهان"))
    feed_tag = article.feed.tag

    assert_equal [ feed_tag.name_fa ], TagGenerator.tags_for(article)

    TagGenerator.attach(article, [ { name_fa: "ایران", name_en: "Iran" }, "اقتصاد" ])

    article.reload
    assert_equal [ feed_tag.name_fa, "ایران", "اقتصاد" ], TagGenerator.tags_for(article)
    assert_equal [ feed_tag.name_en, "Iran" ], TagGenerator.tags_for(article, language: "en")
  end

  test "attach reuses existing tags, fills a missing name, and keeps editor-added tags" do
    existing_tag = Tag.create!(name_fa: "ایران")
    editor_tag = Tag.create!(name_fa: "انتخابات", name_en: "Elections")
    article = create_article
    article.tags << editor_tag

    TagGenerator.attach(article, [ { name_fa: "ایران", name_en: "Iran" } ])

    assert_equal "Iran", existing_tag.reload.name_en
    assert_equal 3, Tag.count # + the feed's tag
    assert_equal [ article.feed.tag, editor_tag, existing_tag ], article.reload.ordered_tags
  end

  test "backfill_feed_tags! gives older articles their feed's tag, once" do
    feed = create_feed(name: "World", name_fa: "جهان")
    article = create_article(feed:)
    article.article_tags.delete_all

    assert_equal 1, TagGenerator.backfill_feed_tags!
    assert_equal [ feed.reload.tag ], article.reload.tags.to_a
    assert_equal 0, TagGenerator.backfill_feed_tags!
  end

  test "import_cached_tags! moves pre-database cached tags into the tags tables" do
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    article = create_article
    Rails.cache.write("article_tags/#{article.id}", %w[ایران اقتصاد])

    assert_equal 1, TagGenerator.import_cached_tags!
    assert_equal %w[ایران اقتصاد], TagGenerator.tags_for(article.reload).last(2)
    assert_equal 0, TagGenerator.import_cached_tags!
  ensure
    Rails.cache = original
  end
end
