# Shortens an article body so a whole post fits a length budget — used to keep
# the text as the photo's caption (Telegram/Bale cap captions at 1024 chars)
# instead of sending the photo and the text as two separate messages.
#
# Trailing paragraphs are dropped first, so the post ends on a complete
# paragraph. Only when the first paragraph alone is still too long is it cut
# mid-text (with an ellipsis).
module CaptionFit
  PARAGRAPH_BREAK = /\n{2,}/

  module_function

  # `measure` returns the length a candidate body will take in the final message
  # (e.g. its HTML-escaped length), so entities are never cut in half.
  def body(raw_body, budget, &measure)
    measure ||= :length.to_proc
    return "" if budget <= 0

    paragraphs = raw_body.to_s.strip.split(PARAGRAPH_BREAK)
    paragraphs.pop while paragraphs.size > 1 && measure.call(paragraphs.join("\n\n")) > budget

    text = paragraphs.join("\n\n")
    return text if measure.call(text) <= budget

    # A single paragraph that is still too long: cut it, shrinking in
    # proportion to the overshoot (escaping can inflate length up to 6x) and by
    # at least one char per round so the loop always ends.
    limit = [ budget, text.length ].min
    loop do
      candidate = text.truncate(limit)
      return candidate if measure.call(candidate) <= budget || limit <= 1

      limit = [ limit * budget / measure.call(candidate), limit - 1 ].min
    end
  end
end
