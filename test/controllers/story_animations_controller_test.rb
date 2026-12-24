require "test_helper"

class StoryAnimationsControllerTest < ActionDispatch::IntegrationTest
  BROWSER = { "User-Agent" => "Mozilla/5.0 Safari" }.freeze
  setup do
    StoryAnimation.directory = Pathname(Dir.mktmpdir)
    @story = create_translation(rewrite: create_rewrite(article: create_article(attrs: { published_at: Time.current })))
    run = StoryAnimationRun.create!(day: Date.yesterday, starts_at: 1.day.ago, ends_at: Time.current, planned_at: Time.current)
    @animation = run.story_animations.create!(bubble_key: "posted", name: "خواندنی‌ها", position: 0, status: "done",
                                             translation_ids: [ @story.id ], file_key: "1-abc", story_count: 1)
    File.write(@animation.zip_path, "0123456789")
    File.write(@animation.poster_path, "jpg")
  end

  teardown do
    FileUtils.rm_rf(StoryAnimation.directory)
    StoryAnimation.directory = nil
  end

  test "the Persian front page offers the zips, other pages don't" do
    get root_path
    assert_select ".story-zips a[href=?][download=?]", zip_url, "khabarestan-#{Date.yesterday.iso8601}-1.zip", 1
    assert_select ".story-zips a[download] img", 1, "the picture is the download link"
    assert_select ".story-zips .btn", 0
    assert_select ".story-zips li small", 0, "no visible picture count"
    assert_select ".story-zips a[download][aria-label*=?]", "دانلود ۱ تصویر", 1
    get en_root_path
    assert_select ".story-zips", 0
    get category_path(category: "technology")
    assert_select ".story-zips", 0
  end

  test "a feed's zip is titled with the Persian publisher and feed names only" do
    feed = create_feed(name: "World", name_fa: "جهان")
    feed.publisher.update!(name: "Example News", name_fa: "اخبار نمونه")
    story = create_translation(rewrite: create_rewrite(article: create_article(feed:, attrs: { published_at: Time.current })))
    # Stored name is the old English form; the page must still show Persian.
    @animation.story_animation_run.story_animations.create!(
      bubble_key: feed.id.to_s, name: "Example News · World", position: 1, status: "done",
      translation_ids: [ story.id ], file_key: "2-abc", story_count: 1
    ).tap { |animation| File.write(animation.zip_path, "zip") }

    get root_path

    assert_select ".story-zips li > span", text: "اخبار نمونه · جهان"
    assert_select ".story-zips li > span", text: /Example|World/, count: 0
  end

  test "an old video row is not offered" do
    FileUtils.rm_f(@animation.zip_path)
    File.write(@animation.old_video_path, "mp4")
    get root_path
    assert_select ".story-zips", 0
    get zip_url
    assert_response :not_found
  end

  test "serves the zip as a download, whole and in ranges" do
    get zip_url
    assert_response :success
    assert_equal [ "application/zip", "0123456789" ], [ response.media_type, response.body ]
    assert_match(/\Aattachment; filename="khabarestan-[\d-]+-1\.zip"/, response.headers["Content-Disposition"])

    get zip_url, headers: { "Range" => "bytes=2-4" }
    assert_response :partial_content
    assert_equal [ "234", "bytes 2-4/10" ], [ response.body, response.headers["Content-Range"] ]

    get story_zip_poster_path(id: @animation.id, key: "1-abc")
    assert_equal "image/jpeg", response.media_type
  end

  test "hidden, withdrawn and wrongly addressed zips are not served" do
    get story_zip_path(id: @animation.id, key: "guess")
    assert_response :not_found
    @story.archive!
    get zip_url
    assert_response :not_found
    @story.unarchive!
    @animation.update!(published: false)
    get zip_url
    assert_response :not_found
    post story_zip_view_path(id: @animation.id), headers: BROWSER
    assert_response :not_found
  end

  test "counts downloads per day, but not bots or a repeat visitor" do
    Rails.stub(:cache, ActiveSupport::Cache::MemoryStore.new) do
      2.times { post story_zip_view_path(id: @animation.id), headers: BROWSER }
      post story_zip_view_path(id: @animation.id), headers: { "User-Agent" => "Googlebot/2.1" }
      post story_zip_view_path(id: @animation.id), headers: BROWSER.merge("REMOTE_ADDR" => "203.0.113.9")
    end
    assert_response :no_content
    assert_equal [ [ Date.current, 2 ] ], StoryAnimationView.pluck(:day, :count)
  end

  test "admin sees zips and downloads, sets the time, hides and shows" do
    log_in_as
    StoryAnimationView.create!(story_animation: @animation, day: Date.current, count: 7)
    get admin_story_animations_path
    assert_select "#story_animation_#{@animation.id}", /7 downloads/
    assert_select ".daily-views td", "7"
    get download_admin_story_animation_path(@animation)
    assert_equal "0123456789", response.body

    patch settings_admin_story_animations_path, params: { story_animation_setting: { send_time: "21:15", time_zone: "Europe/Berlin" } }
    assert_equal [ "21:15", "Europe/Berlin" ], StoryAnimationSetting.current.then { |s| [ s.send_time, s.time_zone ] }
    patch settings_admin_story_animations_path, params: { story_animation_setting: { send_time: "25:00", time_zone: "UTC" } }
    assert_response :unprocessable_entity

    patch admin_story_animation_path(@animation), params: { published: "0" }
    assert_not @animation.reload.published?
    @animation.update!(status: "failed", attempts: 3)
    post retry_admin_story_animation_path(@animation)
    assert_equal [ "pending", 0 ], [ @animation.reload.status, @animation.attempts ]
  end

  test "admin sends zips to the bot again, one or a whole day" do
    log_in_as
    @animation.update!(sent_at: 1.hour.ago)
    get admin_story_animations_path
    assert_select "form[action=?]", resend_admin_story_animation_path(@animation)
    assert_select "form[action=?]", resend_run_admin_story_animations_path

    post resend_admin_story_animation_path(@animation)
    assert_redirected_to admin_story_animations_path
    @animation.reload
    assert_equal [ "pending", 0, nil ], [ @animation.status, @animation.attempts, @animation.sent_at ]
    assert @animation.zip?, "the finished zip is kept, only sending is repeated"

    @animation.update!(status: "done", sent_at: Time.current)
    post resend_run_admin_story_animations_path, params: { run_id: @animation.story_animation_run_id }
    assert_equal [ "pending", nil ], [ @animation.reload.status, @animation.sent_at ]
  end

  test "admin regenerates a zip: files and pictures are removed and it is queued again" do
    log_in_as
    @animation.update!(sent_at: 1.hour.ago)
    picture = Pathname(Dir.mktmpdir).join("p.jpg")
    File.write(picture, "old")
    removed = []
    fake = Object.new
    fake.define_singleton_method(:remove) { removed << true }

    get admin_story_animations_path
    assert_select "form[action=?]", regenerate_admin_story_animation_path(@animation)
    assert_select "form[action=?]", regenerate_run_admin_story_animations_path

    StoryPicture.stub(:new, fake) { post regenerate_admin_story_animation_path(@animation) }

    @animation.reload
    assert_equal [ "pending", nil, nil ], [ @animation.status, @animation.file_key, @animation.sent_at ]
    assert_not File.exist?(File.join(StoryAnimation.directory, "1-abc.zip"))
    assert_not File.exist?(File.join(StoryAnimation.directory, "1-abc.jpg"))
    assert_equal [ true ], removed, "the story's drawn picture is removed"
  end

  test "editors cannot regenerate" do
    log_in_as(create_editor_user)
    post regenerate_admin_story_animation_path(@animation)
    assert_equal "1-abc", @animation.reload.file_key
  end

  test "admin can plan today's zips now, but not twice for one day" do
    log_in_as
    @animation.story_animation_run.update!(day: 10.days.ago.to_date) # keep the setup run off the day being planned
    assert_difference -> { StoryAnimationRun.count }, 1 do
      post make_now_admin_story_animations_path
    end
    assert_no_difference -> { StoryAnimationRun.count } do
      post make_now_admin_story_animations_path
    end
    assert_match(/already has zips/, flash[:alert])
  end

  test "editors cannot trigger sending" do
    log_in_as(create_editor_user)
    post resend_admin_story_animation_path(@animation)
    assert_equal "done", @animation.reload.status
    assert_no_difference -> { StoryAnimationRun.count } do
      post make_now_admin_story_animations_path
    end
  end

  test "only admins change settings, and visitors see nothing in the admin" do
    get download_admin_story_animation_path(@animation)
    assert_redirected_to admin_login_path
    log_in_as(create_editor_user)
    get admin_story_animations_path
    assert_response :success
    assert_select "form[action=?]", settings_admin_story_animations_path, 0
    patch settings_admin_story_animations_path, params: { story_animation_setting: { send_time: "21:15", time_zone: "UTC" } }
    assert_equal 0, StoryAnimationSetting.count
  end

  private

  def zip_url = story_zip_path(id: @animation.id, key: "1-abc")
end
