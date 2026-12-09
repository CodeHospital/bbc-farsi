# Plain-text body for the social platforms (WhatsApp, Instagram, TikTok):
#
#   📢 <title> #<publisher> #<country>
#
#   <body, truncated so the whole text fits max_length>
#
#   <short link to our story, then the source link (PostLinks)>
#
#   <channel footer, when set>
#
# None of them render HTML. The LLM's Markdown bold (**x**, # headings) is
# turned into WhatsApp's *x* with `markup: :asterisks`; otherwise its markers
# are removed (`:plain`, Instagram/TikTok have no text formatting). See PostMarkup.
module SocialPostText
  module_function

  def build(translation, max_length:, channel_footer: "", markup: :plain)
    header = "📢 #{ShareHashtags.append_to(PostMarkup.plain(translation.translated_title.to_s.strip), translation.article)}\n\n"
    footer = "\n\n#{PostLinks.for(translation)}#{channel_footer}"
    body_budget = [ max_length - header.length - footer.length, 0 ].max
    body = PostMarkup.public_send(markup, translation.translated_body.to_s.strip)

    "#{header}#{body.truncate(body_budget)}#{footer}"
  end
end
