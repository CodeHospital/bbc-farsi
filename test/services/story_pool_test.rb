require "test_helper"

class StoryPoolTest < ActiveSupport::TestCase
  setup do
    StoryPool.enabled = true
    StoryPool.reset!
    @feed = build_feed
    @feed.save!
  end

  teardown do
    StoryPool.enabled = false
    StoryPool.reset!
  end

  test "reuses the list without touching the database inside the check interval" do
    publish("one")
    first = StoryPool.stories

    assert_no_queries { assert_same first, StoryPool.stories }
  end

  test "picks up a new story after the check interval" do
    publish("one")
    StoryPool.stories
    publish("two")
    assert_equal 1, StoryPool.stories.size

    expire_snapshot
    assert_equal 2, StoryPool.stories.size
  end

  test "keeps the same list when nothing changed" do
    publish("one")
    first = StoryPool.stories
    expire_snapshot

    assert_same first, StoryPool.stories
  end

  test "serves the previous list while another thread rebuilds it" do
    publish("one")
    previous = StoryPool.stories
    expire_snapshot
    lock = StoryPool.instance_variable_get(:@refresh_lock)
    lock.lock

    assert_no_queries { assert_same previous, Thread.new { StoryPool.stories }.value }
  ensure
    lock&.unlock if lock&.owned?
  end

  test "keeps only the newest version and skips archived articles" do
    translation = publish("one")
    newer = translation.article.translations.create!(rewrite: translation.rewrite, translated_title: "newer",
                                                     status: "completed", created_at: 1.minute.from_now)
    publish("hidden").article.archive!

    assert_equal [ newer ], StoryPool.stories
  end

  private

  def publish(title)
    article = @feed.articles.create!(title: title, url: "https://example.com/#{title}", status: "translated", published_at: Time.current)
    rewrite = article.rewrites.create!(content: "text", status: "completed")
    article.translations.create!(rewrite: rewrite, translated_title: title, status: "completed")
  end

  def expire_snapshot
    snapshot = StoryPool.instance_variable_get(:@snapshot)
    StoryPool.instance_variable_set(:@snapshot, snapshot.with(checked_at: snapshot.checked_at - 60))
  end
end
