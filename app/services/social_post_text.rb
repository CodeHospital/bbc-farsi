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
# None of them render HTML, and their own markup (WhatsApp's *bold*) would
# misfire on LLM-written Persian text, so it stays plain.
module SocialPostText
  module_function

  def build(translation, max_length:, channel_footer: "")
    header = "📢 #{ShareHashtags.append_to(translation.translated_title.to_s.strip, translation.article)}\n\n"
    footer = "\n\n#{PostLinks.for(translation)}#{channel_footer}"
    body_budget = [ max_length - header.length - footer.length, 0 ].max

    "#{header}#{translation.translated_body.to_s.strip.truncate(body_budget)}#{footer}"
  end
end
