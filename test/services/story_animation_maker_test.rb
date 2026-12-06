require "test_helper"

class StoryAnimationMakerTest < ActiveSupport::TestCase
  test "bubble names use the Persian publisher and feed names, falling back to English" do
    persian_feed = create_feed(name: "World", name_fa: "جهان")
    persian_feed.publisher.update!(name: "Example News", name_fa: "اخبار نمونه")
    english_only_feed = create_feed(name: "Science")
    english_only_feed.publisher.update!(name_fa: nil)

    assert_equal "اخبار نمونه · جهان", DailyStories.bubble_name(persian_feed)
    assert_equal "#{english_only_feed.publisher.name} · Science", DailyStories.bubble_name(english_only_feed)
  end

  SEND_URL = "https://api.telegram.org/botadmin-bot-token/sendDocument".freeze
  # 00:30 on 3 December in Tehran (UTC+3:30).
  AFTER_MIDNIGHT = Time.utc(2026, 12, 2, 21, 0)

  setup do
    stub_telegram_admin_bot_config
    StoryAnimation.directory = Pathname(Dir.mktmpdir)
    @feeds = [ create_feed(name: "One"), create_feed(name: "Two") ]
    travel_to AFTER_MIDNIGHT
  end

  teardown do
    FileUtils.rm_rf(StoryAnimation.directory)
    StoryAnimation.directory = nil
    restore_telegram_admin_bot_config
  end

  test "makes and sends one zip per bubble, once" do
    older = story(Time.utc(2026, 12, 2, 10, 0), @feeds[0])
    newer = story(Time.utc(2026, 12, 2, 12, 0), @feeds[1])
    posted = story(Time.utc(2026, 12, 2, 9, 0), @feeds[0])
    TelegramPost.create!(translation: posted, telegram_channel: create_channel, status: "posted", posted_at: Time.current)
    story(Time.utc(2026, 12, 2, 20, 45), @feeds[0]) # already the next day in Tehran
    story(Time.utc(2026, 12, 1, 20, 0), @feeds[0])  # the day before
    upload = stub_request(:post, SEND_URL).to_return(status: 200, body: "{}")

    2.times { run_due }

    assert_requested upload, times: 3
    assert_requested(:post, SEND_URL) { |request| request.body.include?('filename="khabarestan-2026-12-02-1.zip"') }
    run = StoryAnimationRun.sole
    assert_equal Date.new(2026, 12, 2), run.day
    assert_equal [ [ "posted", [ posted.id ] ], [ @feeds[1].id.to_s, [ newer.id ] ], [ @feeds[0].id.to_s, [ older.id ] ] ],
                 run.story_animations.map { |row| [ row.bubble_key, row.translation_ids ] }
    assert run.story_animations.all? { |row| row.status == "done" && row.sent_at && row.zip_path.exist? && row.poster_path.exist? }
    assert_equal [ StoryZip.caption(newer) ], @packed[1].map(&:caption)
    assert_includes @packed[1].sole.caption, PostLinks.for(newer)
  end

  test "a failed send is retried without rebuilding, and does not stop the others" do
    story(Time.utc(2026, 12, 2, 12, 0), @feeds[0])
    story(Time.utc(2026, 12, 2, 11, 0), @feeds[1])
    stub_request(:post, SEND_URL).to_return({ status: 500, body: "no" }, { status: 200, body: "{}" })

    run_due
    assert_equal %w[done failed], StoryAnimation.pluck(:status).sort
    assert_equal 2, StoryAnimation.front_page.size

    key = StoryAnimation.find_by(status: "failed").file_key
    run_due
    assert_equal %w[done done], StoryAnimation.pluck(:status)
    assert StoryAnimation.exists?(file_key: key)
  end

  test "gives up after three tries until an admin retries" do
    story(Time.utc(2026, 12, 2, 12, 0), @feeds[0])
    upload = stub_request(:post, SEND_URL).to_return(status: 500)
    5.times { run_due }
    assert_requested upload, times: 3
    StoryAnimation.sole.retry!
    run_due
    assert_requested upload, times: 4
  end

  test "a busy bubble is split, and without a bot zips are still published" do
    stub_telegram_admin_bot_config(bot_token: nil)
    51.times { |minute| story(Time.utc(2026, 12, 2, 12, minute), @feeds[0]) }
    run_due
    assert_equal [ 50, 1 ], StoryAnimation.order(:part).pluck(:story_count)
    assert_equal 2, StoryAnimation.front_page.size
    assert_nil StoryAnimation.first.sent_at
  end

  test "stories unpublished before or after making the zip never show" do
    kept = story(Time.utc(2026, 12, 2, 12, 0), @feeds[0])
    removed = story(Time.utc(2026, 12, 2, 13, 0), @feeds[0])
    stub_request(:post, SEND_URL).to_return(status: 200)
    StoryAnimationRun.plan!(StoryAnimationSetting.current.last_due_at)
    removed.archive!
    run_due
    assert_equal [ kept.id ], StoryAnimation.sole.translation_ids

    kept.archive!
    assert_empty StoryAnimation.front_page
  end

  test "does nothing long after the set time" do
    story(Time.utc(2026, 12, 2, 12, 0), @feeds[0])
    travel_to AFTER_MIDNIGHT + 7.hours
    run_due
    assert_equal 0, StoryAnimationRun.count
  end

  test "uses the admin's time, and a changed time leaves no gap" do
    StoryAnimationSetting.create!(send_time: "20:00", time_zone: "UTC")
    due_at = StoryAnimationSetting.current.last_due_at
    assert_equal Time.utc(2026, 12, 2, 20), due_at
    first = StoryAnimationRun.plan!(due_at)
    assert_equal Date.new(2026, 12, 2), first.day

    StoryAnimationSetting.current.update!(send_time: "06:00")
    second = StoryAnimationRun.plan!(StoryAnimationSetting.current.last_due_at(Time.utc(2026, 12, 4, 6, 1)))
    assert_equal [ first.ends_at, Time.utc(2026, 12, 4, 6) ], [ second.starts_at, second.ends_at ]
  end

  test "old files are removed" do
    stub_request(:post, SEND_URL).to_return(status: 200)
    story(Time.utc(2026, 12, 2, 12, 0), @feeds[0])
    run_due
    path = StoryAnimation.sole.zip_path
    travel_to AFTER_MIDNIGHT + 31.days
    StoryAnimation.remove_old_files
    assert_not path.exist?
    assert_nil StoryAnimation.sole.file_key
  end

  private

  def story(published_at, feed)
    create_translation(rewrite: create_rewrite(article: create_article(feed:, attrs: { published_at: })))
  end

  def run_due
    @packed ||= []
    pack = ->(entries, output) { @packed << entries; File.write(output, "zip"); output }
    still = StoryAnimation.directory.join("still")
    File.write(still, "jpg")
    picture = Object.new
    picture.define_singleton_method(:safely_ensure) { still }
    StoryPicture.stub(:new, picture) { StoryZip.stub(:build, pack) { StoryAnimationMaker.run_due } }
  end
end
