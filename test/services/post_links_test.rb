require "test_helper"

class PostLinksTest < ActiveSupport::TestCase
  setup do
    stub_llmarkt_config(app_base_url: "https://www.khabarestan.com")
    @article = create_article(attrs: { url: "https://www.bbc.co.uk/news/1?at=rss", image_url: "https://ichef.bbci.co.uk/1.jpg", image_resolved_at: Time.current })
    @translation = create_translation(rewrite: create_rewrite(article: @article))
    @short = "https://www.khabarestan.com/l/#{ShortLink.code(@article.id, "fa")}"
    @source = "https://www.bbc.co.uk/news/1"
  end

  teardown { restore_llmarkt_config }

  test "the short link comes before the source" do
    assert_equal "#{@short}\n\n#{@source}", PostLinks.for(@translation)
  end

  test "no short link for a story that isn't on the site" do
    @translation.archive!
    assert_equal @source, PostLinks.for(@translation)
    @translation.unarchive!
    @article.archive!
    assert_equal @source, PostLinks.for(@translation.reload)
  end

  test "every channel's text has both links, even when the body is cut" do
    @translation.update!(translated_body: "متن بلند " * 2000)
    channel = create_channel(footer: "footer")
    both = "#{@short}\n\n#{@source}"
    texts = {
      telegram: TelegramPoster.new.send(:build_message, channel, @translation, limit: 1024),
      bale: BotApiPoster.new.send(:plain_message, @translation, channel, 1024),
      html: BotApiPoster.new.send(:html_message, @translation, channel, 1024),
      social: SocialPostText.build(@translation, max_length: 1024, channel_footer: channel.footer_block),
      tiktok: TiktokPoster.new.send(:description_for, @translation, channel)
    }
    texts.each { |name, text| assert_includes text, both, name }
    assert texts.except(:tiktok).values.all? { |text| text.length <= 1024 }
  end
end
