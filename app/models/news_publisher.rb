# Who wrote a story (not to be confused with the Publisher service, which
# queues channel posts): the news organisation behind a feed, with its Persian
# name and country (used in hashtags, the "read the original" link, story
# pictures and RSS). Edited on the admin Publishers page.
#
# A source (Feed#source) only says how a feed is fetched. Most sources have
# one publisher; germannews, australianews and israelnews gather many.
#
# The constants below describe the publishers of the built-in feed catalogs.
# A feed saved without a publisher gets one from them (NewsPublisher.for_feed), so
# seeded and hand-added feeds always have one. After that the database is
# what counts: editing a publisher in the admin does not touch these.
class NewsPublisher < ApplicationRecord
  has_paper_trail

  has_many :feeds, foreign_key: :publisher_id, inverse_of: :publisher, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: true
  validates :country_code, inclusion: { in: Country::NAMES.keys }, allow_blank: true

  normalizes :domain, with: ->(domain) { domain.strip.downcase.delete_prefix("www.") }
  normalizes :country_code, with: ->(code) { code.strip.upcase }

  # The publisher of each single-publisher source.
  SOURCE_PUBLISHERS = {
    "bbc"       => { name: "BBC News", domain: "bbc.com", url: "https://www.bbc.com/news" },
    "nyt"       => { name: "The New York Times", domain: "nytimes.com", url: "https://www.nytimes.com" },
    "adhocnews" => { name: "Ad Hoc News", domain: "ad-hoc-news.de", url: "https://www.ad-hoc-news.de" },
    "heise"     => { name: "heise online", domain: "heise.de", url: "https://www.heise.de" },
    "france24"  => { name: "France 24", domain: "france24.com", url: "https://www.france24.com" },
    "lemonde"   => { name: "Le Monde", domain: "lemonde.fr", url: "https://www.lemonde.fr" },
    "lefigaro"  => { name: "Le Figaro", domain: "lefigaro.fr", url: "https://www.lefigaro.fr" }
  }.freeze

  # Sources whose catalog (Feed::<SOURCE>_FEEDS) names a publisher per feed:
  # its `publisher:`, or else the feed name, and its `site:`.
  MULTI_PUBLISHER_SOURCES = %w[germannews australianews israelnews].freeze

  # The country each source publishes from (ISO 3166-1 alpha-2, see Country).
  SOURCE_COUNTRY_CODES = {
    "bbc" => "GB", "nyt" => "US", "adhocnews" => "DE", "heise" => "DE",
    "germannews" => "DE", "australianews" => "AU", "israelnews" => "IL",
    "france24" => "FR", "lemonde" => "FR", "lefigaro" => "FR"
  }.freeze

  # Persian spellings of the catalog publishers.
  NAMES_FA = {
    "BBC News" => "بی‌بی‌سی", "The New York Times" => "نیویورک‌تایمز", "Ad Hoc News" => "اد‌هاک‌نیوز",
    "heise online" => "هایزه", "France 24" => "فرانس۲۴", "Le Monde" => "لوموند", "Le Figaro" => "لو‌فیگارو",
    "ABC News" => "ای‌بی‌سی‌نیوز", "Aachener Zeitung" => "آخنر‌تسایتونگ", "Abendzeitung München" => "آبندتسایتونگ مونیخ",
    "Alice Springs News" => "آلیس‌اسپرینگز‌نیوز", "BR" => "بی‌آر", "Brisbane Times" => "بریزبین‌تایمز",
    "Business News" => "بیزنس‌نیوز", "Crikey" => "کرایکی", "DER SPIEGEL" => "اشپیگل", "FOCUS online" => "فوکوس",
    "Frankfurter Allgemeine" => "فرانکفورتر‌آلگماینه", "Freie Presse" => "فرایه‌پرسه", "Globes" => "گلوبز",
    "Goulburn Post" => "گولبرن‌پست", "Haaretz" => "هاآرتص", "Hamburger Morgenpost" => "هامبورگر‌مورگن‌پست",
    "Hannoversche Allgemeine" => "هانوفرشه‌آلگماینه", "Israel National News" => "اسرائیل‌نشنال‌نیوز",
    "JUNGE FREIHEIT" => "یونگه‌فرایهایت", "Kieler Nachrichten" => "کیلر‌ناخریشتن", "Kölner Stadt-Anzeiger" => "کلنر‌اشتات‌آنتسایگر",
    "LVZ" => "ال‌فاو‌زد", "Lübecker Nachrichten" => "لوبکر‌ناخریشتن", "Münstersche Zeitung" => "مونستر‌شه‌تسایتونگ",
    "NDR" => "ان‌دی‌آر", "Oberhessische Presse" => "اوبرهسیشه‌پرسه", "Ostsee Zeitung" => "اوستزه‌تسایتونگ",
    "PerthNow" => "پرث‌نائو", "Ruhr Nachrichten" => "رور‌ناخریشتن", "SBS News" => "اس‌بی‌اس‌نیوز",
    "SWR" => "اس‌دبلیو‌آر", "Squirrel News" => "اسکوئرل‌نیوز", "Stern" => "اشترن", "Stuttgart Journal" => "اشتوتگارت‌ژورنال",
    "Süddeutsche Zeitung" => "زود‌دویچه‌تسایتونگ", "The Age" => "ایج", "The Canberra Times" => "کانبرا‌تایمز",
    "The GC Minute" => "جی‌سی‌مینت", "The Jerusalem Post" => "جروزالم‌پست", "The Sydney Morning Herald" => "سیدنی‌مورنینگ‌هرالد",
    "The West Australian" => "وست‌استرالین", "WAtoday" => "دبلیو‌ای‌تودی", "WDR" => "وی‌دی‌آر", "Werribee News" => "ورِبی‌نیوز",
    "ZEIT ONLINE" => "تسایت", "deutschland.de" => "دویچلند‌دات‌د", "junge Welt" => "یونگه‌ولت", "neues deutschland" => "نویس‌دویچلند",
    "t-online" => "تی‌آنلاین", "tagesschau" => "تاگس‌شاو", "taz" => "تاتس"
  }.freeze

  class << self
    # The feed's publisher: a saved one when it exists, else a new, unsaved
    # one from the catalog (saved with the feed). A feed outside the catalogs
    # reuses a publisher with its host, or gets one named after the feed.
    def for_feed(feed)
      name = catalog_name_for(feed)
      return find_by(name:) || new(catalog.fetch(name)) if name

      host = host_of(feed.url)
      (host.present? && find_by(domain: host)) || find_by(name: feed.name) ||
        new(name: feed.name, domain: host, url: host.present? ? "https://#{host}" : "", country_code: SOURCE_COUNTRY_CODES[feed.source])
    end

    # Name => attributes of every catalog publisher.
    def catalog
      @catalog ||= begin
        entries = SOURCE_PUBLISHERS.to_h { |source, info| [ info[:name], info.merge(country_code: SOURCE_COUNTRY_CODES[source]) ] }
        MULTI_PUBLISHER_SOURCES.each do |source|
          Feed.const_get("#{source.upcase}_FEEDS").each do |feed_name, attrs|
            name = attrs[:publisher] || feed_name
            entries[name] ||= { name:, domain: host_of(attrs[:site]), url: attrs[:site], country_code: SOURCE_COUNTRY_CODES[source] }
          end
        end
        entries.transform_values { |entry| entry.merge(name_fa: NAMES_FA[entry[:name]]) }.freeze
      end
    end

    # Every catalog domain, with and without `www.` (image lookup allow-list).
    def catalog_domains = catalog.values.flat_map { |entry| [ entry[:domain], "www.#{entry[:domain]}" ] }.uniq

    private

    def catalog_name_for(feed)
      return SOURCE_PUBLISHERS.dig(feed.source, :name) unless MULTI_PUBLISHER_SOURCES.include?(feed.source)

      @catalog_names_by_url ||= MULTI_PUBLISHER_SOURCES.each_with_object({}) do |source, names|
        Feed.const_get("#{source.upcase}_FEEDS").each { |feed_name, attrs| names[attrs[:url]] = attrs[:publisher] || feed_name }
      end
      @catalog_names_by_url[feed.url]
    end

    def host_of(url)
      URI.parse(url.to_s).host.to_s.delete_prefix("www.")
    rescue URI::InvalidURIError
      ""
    end
  end

  # The name for posts and pages in a language; Persian falls back to English.
  def name_in(lang) = (lang.to_s == "en" ? nil : name_fa.presence) || name
end
