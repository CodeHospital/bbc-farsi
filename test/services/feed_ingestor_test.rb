require "test_helper"

class FeedIngestorTest < ActiveSupport::TestCase
  setup do
    @feed   = create_feed(enabled: true)
  end

  test "skips the analysis when the analyze prompt has no model, still rewrites" do
    assign_prompt_models!(analyze: nil)
    new_articles = [ { title: "Story A", url: "https://bbc.co.uk/news/no-analysis", description: "d", published_at: Time.current, status: "pending" } ]

    stub_fetcher(returns: new_articles) { FeedIngestor.run }

    assert_equal %w[rewrite], Task.order(:id).last(1).map(&:kind)
    assert_equal 1, Task.count
  end

  test "creates articles and an analyze + rewrite Task per new article" do
    new_articles = [
      { title: "Story A", url: "https://bbc.co.uk/news/a", description: "d", published_at: Time.current, status: "pending" },
      { title: "Story B", url: "https://bbc.co.uk/news/b", description: "d", published_at: Time.current, status: "pending" }
    ]

    stub_fetcher(returns: new_articles) do
      assert_difference("Article.count", 2) do
        assert_difference("Task.count", 4) { assert_equal 2, FeedIngestor.run }
      end
    end

    assert_equal %w[analyze rewrite analyze rewrite], Task.order(:id).last(4).map(&:kind)
    assert_equal %w[pending pending], Article.order(:id).last(2).map(&:analysis_status)
  end

  test "analyze tasks use the analyze prompt's model, rewrites the rewrite prompts' model" do
    assign_prompt_models!(analyze: "gemma3:27b")
    new_articles = [ { title: "Story A", url: "https://bbc.co.uk/news/analysis-a", description: "d", published_at: Time.current, status: "pending" } ]

    stub_fetcher(returns: new_articles) { FeedIngestor.run }

    analyze_task, rewrite_task = Task.order(:id).last(2)
    assert_equal [ "analyze", "gemma3:27b" ], [ analyze_task.kind, analyze_task.model ]
    assert_equal [ "rewrite", "qwen3:14b" ], [ rewrite_task.kind, rewrite_task.model ]
  end

  test "a failing analyze enqueue never blocks the rewrite" do
    new_articles = [ { title: "Story A", url: "https://bbc.co.uk/news/a", description: "d", published_at: Time.current, status: "pending" } ]

    Task.stub(:enqueue_analyze, ->(*) { raise "broken prompt" }) do
      stub_fetcher(returns: new_articles) do
        assert_difference("Task.count", 1) { FeedIngestor.run }
      end
    end

    assert_equal "rewrite", Task.order(:id).last.kind
  end

  test "skips already-existing articles and creates no tasks for them" do
    existing = create_article(feed: @feed)
    known    = [ { title: existing.title, url: existing.url, description: "d", published_at: Time.current, status: "pending" } ]

    stub_fetcher(returns: known) do
      assert_no_difference([ "Article.count", "Task.count" ]) do
        assert_equal 0, FeedIngestor.run
      end
    end
  end

  test "skips disabled feeds" do
    @feed.update!(enabled: false)
    fetched = false

    fake = Object.new
    fake.define_singleton_method(:fetch) { |_feed| fetched = true; [] }
    BbcFeedFetcher.stub(:new, fake) { FeedIngestor.run }

    assert_not fetched, "fetcher should not be called for disabled feeds"
  end

  test "routes NYT feeds to NytFeedFetcher and BBC feeds to BbcFeedFetcher" do
    nyt_feed = create_feed(source: "nyt", url: "https://rss.nytimes.com/services/xml/rss/nyt/test-#{SecureRandom.hex(6)}.xml")

    bbc_fake = Object.new
    bbc_fake.define_singleton_method(:fetch) { |_feed| [] }
    nyt_fake = Object.new
    seen_feed_ids = []
    nyt_fake.define_singleton_method(:fetch) { |feed| seen_feed_ids << feed.id; [] }

    BbcFeedFetcher.stub(:new, bbc_fake) do
      NytFeedFetcher.stub(:new, nyt_fake) { FeedIngestor.run }
    end

    assert_equal [ nyt_feed.id ], seen_feed_ids
  end

  test "routes Ad Hoc News feeds to AdhocnewsFeedFetcher" do
    adhocnews_feed = create_feed(source: "adhocnews", url: "https://www.ad-hoc-news.de/rss/test-#{SecureRandom.hex(6)}.xml")

    bbc_fake = Object.new
    bbc_fake.define_singleton_method(:fetch) { |_feed| [] }
    adhocnews_fake = Object.new
    seen_feed_ids = []
    adhocnews_fake.define_singleton_method(:fetch) { |feed| seen_feed_ids << feed.id; [] }

    BbcFeedFetcher.stub(:new, bbc_fake) do
      AdhocnewsFeedFetcher.stub(:new, adhocnews_fake) { FeedIngestor.run }
    end

    assert_equal [ adhocnews_feed.id ], seen_feed_ids
  end

  test "routes heise feeds to HeiseFeedFetcher" do
    heise_feed = create_feed(source: "heise", url: "https://www.heise.de/rss/test-#{SecureRandom.hex(6)}.xml")

    bbc_fake = Object.new
    bbc_fake.define_singleton_method(:fetch) { |_feed| [] }
    heise_fake = Object.new
    seen_feed_ids = []
    heise_fake.define_singleton_method(:fetch) { |feed| seen_feed_ids << feed.id; [] }

    BbcFeedFetcher.stub(:new, bbc_fake) do
      HeiseFeedFetcher.stub(:new, heise_fake) { FeedIngestor.run }
    end

    assert_equal [ heise_feed.id ], seen_feed_ids
  end

  test "routes German News feeds to GermanNewsFeedFetcher" do
    german_feed = create_feed(source: "germannews", url: "https://www.tagesschau.de/rss/test-#{SecureRandom.hex(6)}.xml")

    bbc_fake = Object.new
    bbc_fake.define_singleton_method(:fetch) { |_feed| [] }
    german_fake = Object.new
    seen_feed_ids = []
    german_fake.define_singleton_method(:fetch) { |feed| seen_feed_ids << feed.id; [] }

    BbcFeedFetcher.stub(:new, bbc_fake) do
      GermanNewsFeedFetcher.stub(:new, german_fake) { FeedIngestor.run }
    end

    assert_equal [ german_feed.id ], seen_feed_ids
  end

  test "routes Australian News feeds to AustraliaNewsFeedFetcher" do
    au_feed = create_feed(source: "australianews", url: "https://www.abc.net.au/news/test-#{SecureRandom.hex(6)}.xml")

    bbc_fake = Object.new
    bbc_fake.define_singleton_method(:fetch) { |_feed| [] }
    au_fake = Object.new
    seen_feed_ids = []
    au_fake.define_singleton_method(:fetch) { |feed| seen_feed_ids << feed.id; [] }

    BbcFeedFetcher.stub(:new, bbc_fake) do
      AustraliaNewsFeedFetcher.stub(:new, au_fake) { FeedIngestor.run }
    end

    assert_equal [ au_feed.id ], seen_feed_ids
  end

  test "routes Israel News feeds to IsraelNewsFeedFetcher" do
    il_feed = create_feed(source: "israelnews", url: "https://www.haaretz.com/test-#{SecureRandom.hex(6)}.xml")

    bbc_fake = Object.new
    bbc_fake.define_singleton_method(:fetch) { |_feed| [] }
    il_fake = Object.new
    seen_feed_ids = []
    il_fake.define_singleton_method(:fetch) { |feed| seen_feed_ids << feed.id; [] }

    BbcFeedFetcher.stub(:new, bbc_fake) do
      IsraelNewsFeedFetcher.stub(:new, il_fake) { FeedIngestor.run }
    end

    assert_equal [ il_feed.id ], seen_feed_ids
  end

  test "still ingests articles when the rewrite prompts have no model (no task)" do
    assign_prompt_models!(rewrite: nil)
    new_articles = [ { title: "Story A", url: "https://bbc.co.uk/news/a", description: "d", published_at: Time.current, status: "pending" } ]

    stub_fetcher(returns: new_articles) do
      assert_difference("Article.count", 1) do
        assert_no_difference("Task.count") { FeedIngestor.run }
      end
    end
  end

  test "run_one creates a new article, enqueues a task, and reports ignored entries" do
    report = {
      entries: [ { title: "Story A", url: "https://bbc.co.uk/news/a", description: "d", published_at: Time.current, status: "pending" } ],
      ignored: [ { title: "Watch: clip", url: "https://bbc.co.uk/news/watch-1", reason: "title contains skip phrase \"Watch:\"" } ],
      error: nil
    }

    result = nil
    stub_fetcher_report(returns: report) do
      assert_difference("Article.count", 1) do
        assert_difference("Task.count", 2) { result = FeedIngestor.run_one(@feed) }
      end
    end

    assert_equal 1, result[:new_count]
    assert_equal 0, result[:updated_count]
    assert_equal 1, result[:skipped].size
    assert_match(/Watch:/, result[:skipped].first[:reason])
  end

  test "run_one updates an existing article whose content changed" do
    existing = create_article(feed: @feed, attrs: { title: "Old title", description: "old desc" })
    report = {
      entries: [ { title: "New title", url: existing.url, description: "old desc", published_at: existing.published_at, status: "pending" } ],
      ignored: [],
      error: nil
    }

    result = nil
    stub_fetcher_report(returns: report) do
      assert_no_difference("Article.count") { result = FeedIngestor.run_one(@feed) }
    end

    assert_equal 0, result[:new_count]
    assert_equal 1, result[:updated_count]
    assert_equal "New title", existing.reload.title
  end

  test "run_one skips an existing article with no changes and explains why" do
    existing = create_article(feed: @feed, attrs: { title: "Same title", description: "same desc" })
    report = {
      entries: [ { title: "Same title", url: existing.url, description: "same desc", published_at: existing.published_at, status: "pending" } ],
      ignored: [],
      error: nil
    }

    result = nil
    stub_fetcher_report(returns: report) do
      assert_no_difference("Article.count") { result = FeedIngestor.run_one(@feed) }
    end

    assert_equal 0, result[:new_count]
    assert_equal 0, result[:updated_count]
    assert_equal 1, result[:skipped].size
    assert_equal "already up to date", result[:skipped].first[:reason]
  end

  test "run_one surfaces a fetch error without touching articles" do
    report = { entries: [], ignored: [], error: "timeout" }

    result = nil
    stub_fetcher_report(returns: report) do
      assert_no_difference("Article.count") { result = FeedIngestor.run_one(@feed) }
    end

    assert_equal "timeout", result[:error]
    assert_equal 0, result[:new_count]
    assert_equal 0, result[:updated_count]
    assert_equal [], result[:skipped]
  end

  test "run_scheduled fetches only feeds scheduled for the current hour" do
    @feed.update!(fetch_hour: 8)
    other_hour  = create_feed(url: "https://feeds.bbci.co.uk/news/nine.rss", fetch_hour: 9)
    unscheduled = create_feed(url: "https://feeds.bbci.co.uk/news/none.rss", fetch_hour: nil)

    result = nil
    fetched_ids = record_fetched_feed_ids { result = FeedIngestor.run_scheduled(at_hour(8)) }

    assert_equal [ @feed.id ], fetched_ids
    assert_not_includes fetched_ids, other_hour.id
    assert_not_includes fetched_ids, unscheduled.id
    assert_equal 1, result[:feed_count]
  end

  test "run_scheduled skips a scheduled feed that is disabled" do
    @feed.update!(fetch_hour: 8, enabled: false)

    result = nil
    fetched_ids = record_fetched_feed_ids { result = FeedIngestor.run_scheduled(at_hour(8)) }

    assert_empty fetched_ids
    assert_equal 0, result[:feed_count]
  end

  test "run_scheduled ingests articles and enqueues rewrite tasks like a manual fetch" do
    @feed.update!(fetch_hour: 8)
    new_articles = [
      { title: "Story A", url: "https://bbc.co.uk/news/a", description: "d", published_at: Time.current, status: "pending" }
    ]

    result = nil
    stub_fetcher(returns: new_articles) do
      assert_difference("Article.count", 1) do
        assert_difference("Task.count", 2) { result = FeedIngestor.run_scheduled(at_hour(8)) }
      end
    end

    assert_equal 1, result[:new_count]
    assert_equal 1, result[:feed_count]
  end

  test "run_scheduled fetches a feed at most once per hour slot" do
    @feed.update!(fetch_hour: 8)

    first_sweep  = record_fetched_feed_ids { FeedIngestor.run_scheduled(at_hour(8, minute: 0)) }
    second_sweep = record_fetched_feed_ids { FeedIngestor.run_scheduled(at_hour(8, minute: 30)) }

    assert_equal [ @feed.id ], first_sweep
    assert_empty second_sweep, "a second sweep in the same hour should not re-fetch the feed"
  end

  test "run_scheduled fetches again once the hour slot turns over" do
    @feed.update!(fetch_hour: 8)
    record_fetched_feed_ids { FeedIngestor.run_scheduled(at_hour(8)) }

    @feed.update!(fetch_hour: 9)
    next_hour_sweep = record_fetched_feed_ids { FeedIngestor.run_scheduled(at_hour(9)) }

    assert_equal [ @feed.id ], next_hour_sweep
  end

  test "run_scheduled records when a feed was last auto-fetched" do
    @feed.update!(fetch_hour: 8)
    assert_nil @feed.last_scheduled_fetch_at

    record_fetched_feed_ids { FeedIngestor.run_scheduled(at_hour(8)) }

    assert_not_nil @feed.reload.last_scheduled_fetch_at
  end

  private

  # A local Time in the given hour — run_scheduled compares against the
  # server's local clock (Time.now), not Time.zone.
  def at_hour(hour, minute: 0)
    Time.new(2026, 9, 19, hour, minute, 0)
  end

  # Runs the block with every fetcher stubbed out, returning the ids of the
  # feeds that actually got fetched.
  def record_fetched_feed_ids(&block)
    fetched_ids = []
    fake = Object.new
    fake.define_singleton_method(:fetch) { |feed| fetched_ids << feed.id; [] }
    BbcFeedFetcher.stub(:new, fake, &block)
    fetched_ids
  end

  def stub_fetcher(returns:, &block)
    fake = Object.new
    fake.define_singleton_method(:fetch) { |_feed| returns }
    BbcFeedFetcher.stub(:new, fake, &block)
  end

  def stub_fetcher_report(returns:, &block)
    fake = Object.new
    fake.define_singleton_method(:fetch_with_report) { |_feed| returns }
    BbcFeedFetcher.stub(:new, fake, &block)
  end
end
