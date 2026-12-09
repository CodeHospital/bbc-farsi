# Turns the bits of Markdown LLMs put into translated text — `**bold**`,
# `__bold__` and `# heading` lines — into each channel's own markup, so a post
# shows "**مالیات:**" as bold instead of literal asterisks.
#
# - html:      for Telegram's (and compatible APIs') HTML parse_mode. Escapes
#              the text first, so only our <b> tags reach the channel.
# - asterisks: `*bold*`, the markup WhatsApp and Bale render without a
#              parse_mode.
# - plain:     markers removed, for platforms with no text formatting
#              (Instagram, TikTok).
#
# Only markers on one line with text between them count as a pair. Unpaired
# markers (e.g. after CaptionFit cut a paragraph in the middle) are dropped.
module PostMarkup
  BOLD_PAIR      = /(\*\*|__)(?=\S)([^\n]+?)(?<=\S)\1/
  HEADING_LINE   = /^[ \t]*\#{1,6}[ \t]+(.+?)[ \t]*\#*[ \t]*$/
  STRAY_MARKERS  = /\*\*|(?<![\p{L}\p{N}])__|__(?![\p{L}\p{N}])/

  module_function

  def html(text)
    format(CGI.escapeHTML(text.to_s)) { |bold_text| "<b>#{bold_text}</b>" }
  end

  def asterisks(text)
    format(text.to_s) { |bold_text| "*#{bold_text}*" }
  end

  def plain(text)
    format(text.to_s) { |bold_text| bold_text }
  end

  def format(text, &wrap_bold)
    text.gsub(HEADING_LINE) { wrap_bold.call(unmark(Regexp.last_match(1))) }
        .gsub(BOLD_PAIR) { wrap_bold.call(Regexp.last_match(2)) }
        .gsub(STRAY_MARKERS, "")
  end

  # A heading's own text may carry bold markers too ("## **Title**").
  def unmark(heading_text) = heading_text.gsub(BOLD_PAIR, '\2').gsub(STRAY_MARKERS, "")
end
