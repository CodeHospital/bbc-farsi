require "test_helper"

class StoryZipTest < ActiveSupport::TestCase
  setup { @directory = Dir.mktmpdir }
  teardown { FileUtils.rm_rf(@directory) }

  test "packs each picture with its caption, in order and unchanged" do
    entries = %w[first second third].map do |text|
      picture = File.join(@directory, "#{text}.jpg").tap { |path| File.binwrite(path, "#{text} picture bytes \xFF\xD8".b) }
      StoryZip::Entry.new(picture:, caption: "عنوان #{text}\n\nمتن خبر\nhttps://example.com/#{text}")
    end
    output = Pathname(@directory).join("stories.zip")

    StoryZip.build(entries, output)

    assert_equal [ output.to_s ], Dir.glob(File.join(@directory, "*.zip")), "no half-written file is left"
    unpacked = read_zip(output.binread)
    assert_equal %w[01.jpg 01.txt 02.jpg 02.txt 03.jpg 03.txt], unpacked.keys
    assert_equal File.binread(entries[1].picture), unpacked["02.jpg"]
    assert_equal entries[2].caption, unpacked["03.txt"].force_encoding("UTF-8")

    if system("which unzip > /dev/null 2>&1")
      assert system("unzip", "-tqq", output.to_s), "unzip should accept the file"
    end
  end

  test "the caption is the shared post text, with the short link and the source" do
    story = create_translation(rewrite: create_rewrite(article: create_article(attrs: { published_at: Time.current })))
    caption = StoryZip.caption(story)

    assert_equal SocialPostText.build(story, max_length: StoryZip::CAPTION_LENGTH), caption
    assert_includes caption, story.translated_title
    assert_includes caption, PostLinks.for(story)
  end

  test "names keep their order past 99 pictures" do
    assert_equal "001", StoryZip.base_name(0, 120)
    assert_equal "12", StoryZip.base_name(11, 50)
  end

  test "refuses an empty list" do
    assert_raises(StoryZip::Error) { StoryZip.build([], File.join(@directory, "empty.zip")) }
  end

  private

  # Reads a zip of stored files through its central directory and checks
  # each file's checksum.
  def read_zip(bytes)
    count, _size, start = bytes[-22..].unpack("x10vVV")
    position = start
    count.times.to_h do
      crc, size, name_length, extra_length, comment_length, offset = bytes[position, 46].unpack("x16VVx4vvvx8V")
      name = bytes[position + 46, name_length]
      position += 46 + name_length + extra_length + comment_length
      local_name_length, local_extra_length = bytes[offset + 26, 4].unpack("vv")
      data = bytes[offset + 30 + local_name_length + local_extra_length, size]
      assert_equal crc, Zlib.crc32(data)
      [ name, data ]
    end
  end
end
