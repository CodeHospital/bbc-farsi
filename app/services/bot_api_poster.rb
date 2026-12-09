# Posts a translated article to a channel on any Telegram-compatible bot API
# other than Telegram itself — Bale (bale.ai) or a custom provider — picked by
# TelegramChannel#poster. Calls `<api_base_url>/bot<token>/sendMessage` with
# chat_id + text, the one method every compatible provider implements.
#
# Plain HTTParty rather than telegram-bot-ruby: that gem parses every response
# into strict Telegram types, and a provider-specific field (or a missing one)
# would raise *after* the message was already delivered — marking a successful
# post as failed.
#
# Message format follows TelegramChannel#effective_message_format:
# - "html": same layout as TelegramPoster, parse_mode HTML, bold title.
# - "plain": no parse_mode. For providers without it — Bale always renders its
#   own Markdown, so HTML tags would show up literally. The LLM's **bold**
#   becomes *bold*, which Bale renders (see PostMarkup).
class BotApiPoster
  MAX_MESSAGE_LENGTH = 4096 # Telegram's limit, which compatible APIs share
  REQUEST_TIMEOUT    = 15   # seconds
  MAX_CAPTION_LENGTH = 1024 # photo caption limit; longer text is sent as a separate message

  class Error < StandardError; end

  def post(translation:, channel:)
    image_url = ArticleImageFetcher.call(translation.article, resolve: true)
    full_text = message_text_for(translation, channel)

    return call_api(channel, "sendMessage", text_payload(channel, full_text)) unless image_url

    # The body is shortened (whole paragraphs from the end first) so the text
    # fits the photo caption and both stay in one post.
    caption_text = message_text_for(translation, channel, limit: MAX_CAPTION_LENGTH)
    caption_fits = caption_text.length <= MAX_CAPTION_LENGTH
    photo_payload = { chat_id: channel.channel_id, photo: image_url }
    photo_payload.merge!(caption_payload(channel, caption_text)) if caption_fits

    begin
      photo_result = call_api(channel, "sendPhoto", photo_payload)
    rescue StandardError => photo_error
      # Best-effort: if the provider can't take the photo, the news still goes out as text.
      Rails.logger.warn "BotApiPoster: photo failed for channel #{channel.id}, sending text only: #{photo_error.message}"
      return call_api(channel, "sendMessage", text_payload(channel, full_text))
    end

    # Only when the title, link and footer alone overflow the caption.
    caption_fits ? photo_result : call_api(channel, "sendMessage", text_payload(channel, full_text))
  end

  private

  def call_api(channel, api_method, payload)
    response = HTTParty.post(
      "#{channel.effective_api_base_url}/bot#{channel.token}/#{api_method}",
      headers: { "Content-Type" => "application/json" },
      body:    payload.to_json,
      timeout: REQUEST_TIMEOUT
    )

    response_payload = response.parsed_response
    return response_payload["result"] if response.success? && response_payload.is_a?(Hash) && response_payload["ok"]

    # Deliberately never includes the request URL — it carries the bot token,
    # and this message ends up in TelegramPost#error_message on the admin UI.
    error_description = response_payload.is_a?(Hash) ? response_payload["description"] : response.body.to_s.truncate(200)
    raise Error, "#{channel.provider_label} #{api_method} failed (HTTP #{response.code}): #{error_description}"
  end

  def message_text_for(translation, channel, limit: MAX_MESSAGE_LENGTH)
    channel.effective_message_format == "html" ? html_message(translation, channel, limit) : plain_message(translation, channel, limit)
  end

  def text_payload(channel, message_text)
    { chat_id: channel.channel_id, text: message_text }.merge(parse_mode_payload(channel))
  end

  def caption_payload(channel, message_text)
    { caption: message_text }.merge(parse_mode_payload(channel))
  end

  def parse_mode_payload(channel)
    channel.effective_message_format == "html" ? { parse_mode: "HTML" } : {}
  end

  def plain_message(translation, channel, limit)
    header = "📢 #{ShareHashtags.append_to(PostMarkup.plain(translation.translated_title), translation.article)}\n\n"
    footer = "\n\n\n#{PostLinks.for(translation)}#{channel.footer_block}"
    body   = CaptionFit.body(translation.translated_body, limit - header.length - footer.length) { |text| PostMarkup.asterisks(text).length }

    "#{header}#{PostMarkup.asterisks(body)}#{footer}"
  end

  def html_message(translation, channel, limit)
    hashtags = ShareHashtags.for(translation.article)
    header = "📢 <b>#{escape(PostMarkup.plain(translation.translated_title))}</b>#{hashtags.empty? ? '' : " #{escape(hashtags)}"}\n\n"
    footer = "\n\n\n#{escape(PostLinks.for(translation))}#{escape(channel.footer_block)}"
    # Measured on the escaped text so an HTML entity is never cut in half.
    body   = CaptionFit.body(translation.translated_body, limit - header.length - footer.length) { |text| PostMarkup.html(text).length }

    # The LLM's Markdown (**bold**, # headings) becomes <b> — see PostMarkup.
    "#{header}#{PostMarkup.html(body)}#{footer}"
  end

  def escape(text) = CGI.escapeHTML(text.to_s)
end
