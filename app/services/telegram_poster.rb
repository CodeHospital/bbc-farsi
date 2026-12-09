require "telegram/bot"

# Posts a translated article to a Telegram channel. Uses HTML parse mode
# (H-8 from plan2.md): the title/body are LLM-generated Persian text that can
# freely contain unbalanced *asterisks*, _underscores_, or [brackets], any of
# which makes Telegram reject the whole message under Markdown parse mode.
# HTML mode only cares about `<`/`>`/`&`, which CGI.escapeHTML neutralizes.
class TelegramPoster
  # Telegram's limit for a photo caption.
  MAX_CAPTION_LENGTH = 1024

  def post(translation:, channel:)
    # url: honours a per-channel override (e.g. a self-hosted Telegram Bot API
    # server); defaults to api.telegram.org. See TelegramChannel#effective_api_base_url.
    bot       = Telegram::Bot::Client.new(channel.token, url: channel.effective_api_base_url)
    image_url = ArticleImageFetcher.call(translation.article, resolve: true)

    # The photo is best-effort: if the provider can't fetch the image, the news
    # still goes out as text.
    return send_photo_then_text(bot, channel, translation, image_url) if image_url

    send_text(bot, channel, build_message(channel, translation))
  end

  private

  def send_text(bot, channel, message)
    bot.api.send_message(chat_id: channel.channel_id, text: message, parse_mode: "HTML")
  end

  # One photo message with the text as its caption. The body is shortened
  # (whole paragraphs from the end first) so the caption fits and the picture
  # and text stay in a single post. Only if the title, link and footer alone
  # overflow the caption does it fall back to the photo followed by the full
  # text, and it also sends the full text if the photo is rejected.
  def send_photo_then_text(bot, channel, translation, image_url)
    caption = build_message(channel, translation, limit: MAX_CAPTION_LENGTH)
    caption_fits = caption.length <= MAX_CAPTION_LENGTH
    photo_options = { chat_id: channel.channel_id, photo: image_url }
    photo_options.merge!(caption:, parse_mode: "HTML") if caption_fits

    begin
      photo_result = bot.api.send_photo(**photo_options)
    rescue StandardError => photo_error
      Rails.logger.warn "TelegramPoster: photo failed for channel #{channel.id}, sending text only: #{photo_error.message}"
      return send_text(bot, channel, build_message(channel, translation))
    end

    caption_fits ? photo_result : send_text(bot, channel, build_message(channel, translation))
  end

  # `limit` shortens the body so the whole message fits that many characters.
  def build_message(channel, translation, limit: nil)
    article = translation.article
    header  = "📢 <b>#{escape(PostMarkup.plain(translation.translated_title))}</b>#{escape(hashtag_suffix(article))}\n\n"
    footer  = "\n\n\n#{escape(PostLinks.for(translation))}#{escape(channel.footer_block)}"
    body    = translation.translated_body.to_s
    body    = CaptionFit.body(body, limit - header.length - footer.length) { |text| PostMarkup.html(text).length } if limit

    # The LLM's Markdown (**bold**, # headings) becomes <b> — see PostMarkup.
    "#{header}#{PostMarkup.html(body)}#{footer}"
  end

  # " #Publisher #Country" after the title, outside the <b> so they stay tappable.
  def hashtag_suffix(article)
    hashtags = ShareHashtags.for(article)
    hashtags.empty? ? "" : " #{hashtags}"
  end

  def escape(text) = CGI.escapeHTML(text.to_s)
end
