# Keeps bots out of anonymous article reports without accounts, cookies,
# third-party captchas, or storing who reported:
#
#   - a signed, expiring, single-use token tied to one article
#   - a small proof-of-work puzzle over that token, solved by the browser
#   - limits per visitor, per article and for the whole site
#
# Visitors are known only by a keyed hash that lives in the cache for at most a
# day and is never linked to a stored report.
class ReportGuard
  MIN_AGE = 3.seconds
  MAX_AGE = 12.hours
  # Leading zero bits required: about 2**14 hashes, a second or so in a browser.
  DIFFICULTY = 14

  ATTEMPTS_PER_VISITOR_PER_HOUR = 10
  REPORTS_PER_VISITOR_PER_DAY = 10
  REPORTS_PER_SITE_PER_HOUR = 200

  class << self
    def token_for(article)
      verifier.generate({ "a" => article.id, "t" => Time.current.to_f, "n" => SecureRandom.hex(8) }, expires_in: MAX_AGE)
    end

    def solved?(token, solution)
      return false unless solution.to_s.match?(/\A\d{1,10}\z/)

      Digest::SHA256.digest("#{token}:#{solution}").unpack1("B*").start_with?("0" * DIFFICULTY)
    end

    def verifier = Rails.application.message_verifier("article_report")
  end

  def initialize(article:, visitor_ip:)
    @article = article
    @visitor = OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "report:#{visitor_ip}")
  end

  # Call first: cheap, and limits guessing.
  def attempt_allowed?
    count("attempts/#{@visitor}", 1.hour) <= ATTEMPTS_PER_VISITOR_PER_HOUR
  end

  def human?(token, solution)
    payload = self.class.verifier.verified(token.to_s)
    payload.is_a?(Hash) && payload["a"] == @article.id &&
      Time.current.to_f - payload["t"].to_f >= MIN_AGE &&
      self.class.solved?(token, solution) &&
      first_time?("token/#{Digest::SHA256.hexdigest(token)}", MAX_AGE)
  end

  def already_reported? = !first_time?("article/#{@article.id}/#{@visitor}", 1.day)

  # Counted only after the puzzle, so junk requests can't use up the site limit.
  def capacity_left?
    count("day/#{@visitor}", 1.day) <= REPORTS_PER_VISITOR_PER_DAY &&
      count("site", 1.hour) <= REPORTS_PER_SITE_PER_HOUR
  end

  private

  def first_time?(key, expiry) = Rails.cache.write("article_reports/#{key}", 1, expires_in: expiry, unless_exist: true)

  # No answer from the cache means no limits, so refuse.
  def count(key, expiry) = Rails.cache.increment("article_reports/#{key}", 1, expires_in: expiry) || Float::INFINITY
end
