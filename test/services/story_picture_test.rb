require "test_helper"

class StoryPictureTest < ActiveSupport::TestCase
  # macOS aborts forked test workers that load libvips; Linux (and a run with
  # PARALLEL_WORKERS=1) draws for real.
  PARENT_PID = Process.pid

  setup do
    skip "libvips can't run in a forked worker on macOS" if RUBY_PLATFORM.include?("darwin") && Process.pid != PARENT_PID
    begin
      require "vips"
    rescue LoadError
      skip "libvips is not installed"
    end
    @directory = Pathname(Dir.mktmpdir)
    StoryPicture.directory = @directory
    @story = create_translation(attrs: { translated_title: "عنوان <خبر> & آزمایشی", translated_body: "متن خبر" })
  end

  teardown do
    StoryPicture.directory = nil
    FileUtils.rm_rf(@directory) if @directory
  end

  test "draws a tall picture for a story without a photo" do
    picture = Vips::Image.new_from_file(StoryPicture.new(@story).ensure!.to_s)
    assert_equal [ 720, 1280 ], [ picture.width, picture.height ]
    assert_equal [ 17, 17, 17 ], picture.getpoint(360, 20).first(3).map(&:round), "the band above the panel is empty"
  end

  test "uses the lead image" do
    plain = StoryPicture.new(@story).ensure!
    photo = Vips::Image.black(300, 200, bands: 3).linear(0, [ 0, 0, 255 ]).cast(:uchar).copy(interpretation: :srgb).jpegsave_buffer
    @story.article.update_columns(image_url: "https://ichef.bbci.co.uk/1.jpg")
    stub_request(:get, "https://ichef.bbci.co.uk/1.jpg").to_return(body: photo, headers: { "Content-Type" => "image/jpeg" })

    path = Resolv.stub(:getaddresses, [ "151.101.0.81" ]) { StoryPicture.new(@story).ensure! }

    assert_not_equal plain, path
    red, _, blue = Vips::Image.new_from_file(path.to_s).getpoint(360, StoryPicture::TOP_PADDING + 20)
    assert_operator blue, :>, red + 100
  end

  test "a broken image falls back to the plain background" do
    @story.article.update_columns(image_url: "https://ichef.bbci.co.uk/2.jpg")
    stub_request(:get, "https://ichef.bbci.co.uk/2.jpg").to_return(body: "junk", headers: { "Content-Type" => "image/jpeg" })
    Resolv.stub(:getaddresses, [ "151.101.0.81" ]) { assert StoryPicture.new(@story).ensure!.exist? }
  end

  test "generate_pending draws recent stories once and removes old files" do
    create_translation(rewrite: create_rewrite(article: create_article(attrs: { published_at: 3.days.ago })))
    old_file = @directory.join("old.jpg")
    File.write(old_file, "x")
    File.utime(10.days.ago.to_time, 10.days.ago.to_time, old_file)

    assert_equal 1, StoryPicture.generate_pending
    assert_equal 0, StoryPicture.generate_pending
    assert_not old_file.exist?
  end
end
