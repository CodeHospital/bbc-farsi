require "test_helper"
require "telegram/bot"

class TelegramPosterTest < ActiveSupport::TestCase
  setup    { stub_article_image_lookup }
  teardown { restore_article_image_lookup }

  setup do
    @channel     = TelegramChannel.new(name: "Khabarestan", token: "123:abc", channel_id: "@khabarestan",
                                       footer: "follow @khabarestan for more")
    @article     = Article.new(title: "Original English title", url: "https://bbc.co.uk/news/1")
    @translation = Translation.new(
      article:          @article,
      translated_title: "عنوان فارسی",
      translated_body:  "متن فارسی خبر"
    )
  end

  test "sends message to the correct channel with HTML parse mode" do
    sent = nil

    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |opts| sent = opts }

    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ::Telegram::Bot::Client.stub(:new, fake_bot) do
      TelegramPoster.new.post(translation: @translation, channel: @channel)
    end

    assert_not_nil sent
    assert_equal "@khabarestan",  sent[:chat_id]
    assert_equal "HTML",       sent[:parse_mode]
    assert_includes sent[:text], "<b>عنوان فارسی</b>"
  end

  test "first line ends with the source and country hashtags, outside the bold title" do
    @article.feed = Feed.new(name: "World", source: "bbc")
    sent = nil
    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |opts| sent = opts }
    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ::Telegram::Bot::Client.stub(:new, fake_bot) do
      TelegramPoster.new.post(translation: @translation, channel: @channel)
    end

    assert_equal "📢 <b>عنوان فارسی</b> #بی‌بی‌سی #انگلیس", sent[:text].lines.first.chomp
  end

  test "ends with the channel's own footer, escaped, and none when blank" do
    @channel.footer = "follow @khabarestan for more & <b>"
    sent = nil
    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |opts| sent = opts }
    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ::Telegram::Bot::Client.stub(:new, fake_bot) do
      TelegramPoster.new.post(translation: @translation, channel: @channel)
      assert sent[:text].end_with?("https://bbc.co.uk/news/1\n\nfollow @khabarestan for more &amp; &lt;b&gt;")

      @channel.footer = nil
      TelegramPoster.new.post(translation: @translation, channel: @channel)
      assert sent[:text].end_with?("https://bbc.co.uk/news/1")
    end
  end

  test "escapes HTML-significant characters in LLM-generated text" do
    @translation.translated_title = "خبر <script>&\"مهم\""
    sent = nil

    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |opts| sent = opts }

    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ::Telegram::Bot::Client.stub(:new, fake_bot) do
      TelegramPoster.new.post(translation: @translation, channel: @channel)
    end

    assert_not_includes sent[:text], "<script>"
    assert_includes sent[:text], CGI.escapeHTML("خبر <script>&\"مهم\"")
  end

  test "message includes bold Persian title" do
    assert_includes actual_message, "<b>عنوان فارسی</b>"
  end

  test "message includes article URL" do
    assert_includes actual_message, "https://bbc.co.uk/news/1"
  end

  test "message includes channel attribution" do
    assert_includes actual_message, "@khabarestan"
  end

  test "connects to the channel's API base URL override (e.g. a self-hosted Bot API server)" do
    @channel.api_base_url = "http://localhost:8081"
    client_arguments = nil
    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |_opts| true }
    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ::Telegram::Bot::Client.stub(:new, ->(token, **options) { client_arguments = [ token, options ]; fake_bot }) do
      TelegramPoster.new.post(translation: @translation, channel: @channel)
    end

    assert_equal [ "123:abc", { url: "http://localhost:8081" } ], client_arguments
  end

  test "defaults to the official Telegram endpoint" do
    client_options = nil
    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |_opts| true }
    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ::Telegram::Bot::Client.stub(:new, ->(_token, **options) { client_options = options; fake_bot }) do
      TelegramPoster.new.post(translation: @translation, channel: @channel)
    end

    assert_equal({ url: "https://api.telegram.org" }, client_options)
  end

  test "sends the image as a photo with the message as caption when it fits" do
    calls = record_api_calls(image_url: "https://ichef.bbci.co.uk/a.jpg")

    assert_equal [ :send_photo ], calls.map(&:first)
    photo_options = calls.first.last
    assert_equal "https://ichef.bbci.co.uk/a.jpg", photo_options[:photo]
    assert_equal "HTML", photo_options[:parse_mode]
    assert_includes photo_options[:caption], "<b>عنوان فارسی</b>"
  end

test "drops trailing paragraphs so a long message stays in one photo post" do
  @translation.translated_body = (1..10).map { |i| "پاراگراف #{i} " + ("خ" * 150) }.join("\n\n")
  calls = record_api_calls(image_url: "https://ichef.bbci.co.uk/a.jpg")

  assert_equal [ :send_photo ], calls.map(&:first)
  caption = calls.first.last[:caption]
  assert_operator caption.length, :<=, TelegramPoster::MAX_CAPTION_LENGTH
  assert_includes caption, "پاراگراف 1 "
  assert_not_includes caption, "پاراگراف 10"
  assert_includes caption, "https://bbc.co.uk/news/1"
  assert_includes caption, "follow @khabarestan for more"
end

test "cuts a single over-long paragraph so the caption still fits" do
  @translation.translated_body = "خ" * 2000
  calls = record_api_calls(image_url: "https://ichef.bbci.co.uk/a.jpg")

  assert_equal [ :send_photo ], calls.map(&:first)
  assert_operator calls.first.last[:caption].length, :<=, TelegramPoster::MAX_CAPTION_LENGTH
end

test "sends the full untrimmed text when the photo is rejected" do
  @translation.translated_body = "خ" * 2000
  calls = record_api_calls(image_url: "https://ichef.bbci.co.uk/a.jpg", photo_error: true)

  assert_equal [ :send_photo, :send_message ], calls.map(&:first)
  assert_includes calls.last.last[:text], "خ" * 2000
end

  test "falls back to text only when the photo is rejected" do
    calls = record_api_calls(image_url: "https://ichef.bbci.co.uk/a.jpg", photo_error: true)

    assert_equal [ :send_photo, :send_message ], calls.map(&:first)
  end

  test "sends text only when the article has no image" do
    assert_equal [ :send_message ], record_api_calls(image_url: nil).map(&:first)
  end

  private

  def record_api_calls(image_url:, photo_error: false)
    calls = []
    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |opts| calls << [ :send_message, opts ] }
    fake_api.define_singleton_method(:send_photo) do |opts|
      calls << [ :send_photo, opts ]
      raise "photo rejected" if photo_error
    end
    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ArticleImageFetcher.stub(:call, image_url) do
      ::Telegram::Bot::Client.stub(:new, fake_bot) do
        TelegramPoster.new.post(translation: @translation, channel: @channel)
      end
    end
    calls
  end

  # Sends through the real TelegramPoster (stubbing only the Telegram HTTP
  # client) so these assertions exercise actual output instead of a
  # hand-built string that could silently drift from the implementation.
  def actual_message
    sent = nil
    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |opts| sent = opts }
    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ::Telegram::Bot::Client.stub(:new, fake_bot) do
      TelegramPoster.new.post(translation: @translation, channel: @channel)
    end

    sent[:text]
  end

  test "the LLM's **bold** Markdown is sent as HTML bold" do
    @translation.translated_body = "**مالیات:** افزایش <۵٪>"
    sent = nil
    fake_api = Object.new
    fake_api.define_singleton_method(:send_message) { |opts| sent = opts }
    fake_bot = Object.new
    fake_bot.define_singleton_method(:api) { fake_api }

    ::Telegram::Bot::Client.stub(:new, fake_bot) do
      TelegramPoster.new.post(translation: @translation, channel: @channel)
    end

    assert_equal "HTML", sent[:parse_mode]
    assert_includes sent[:text], "<b>مالیات:</b> افزایش &lt;۵٪&gt;"
    assert_not_includes sent[:text], "**"
  end
end
