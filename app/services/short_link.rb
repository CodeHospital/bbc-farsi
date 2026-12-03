# Short address of a story in one language: <short_base_url>/<code>, or
# <app_base_url>/l/<code>, which always works.
#
# The code is the article's id and language in hexadecimal, so every story has
# a permanent one without storing anything: even numbers are Persian, odd ones
# English.
module ShortLink
  LANGUAGES = %w[fa en].freeze
  CODE_PATTERN = /[0-9a-f]{1,12}/i

  module_function

  def code(article_id, language) = (article_id * LANGUAGES.size + LANGUAGES.index(language)).to_s(16)

  # [article_id, language]
  def decode(code)
    article_id, language_index = code.to_s.to_i(16).divmod(LANGUAGES.size)
    [ article_id, LANGUAGES[language_index] ]
  end

  # Full address to share, or nil when no public address is configured.
  def url(article_id, language)
    code = code(article_id, language)
    return "#{AppHosts.short_base_url}/#{code}" if AppHosts.short_host_enabled?

    "#{AppHosts.public_base_url}/l/#{code}" if AppHosts.public_base_url.present?
  end
end
