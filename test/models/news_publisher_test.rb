require "test_helper"

class NewsPublisherTest < ActiveSupport::TestCase
  test "every catalog publisher has a Persian name, a country and a home page" do
    NewsPublisher.catalog.each_value do |entry|
      assert entry[:name_fa].present?, "#{entry[:name]} has no Persian name"
      assert entry[:country_code].present?, "#{entry[:name]} has no country"
      assert entry[:url].start_with?("https://"), "#{entry[:name]} home page must be absolute"
    end
    assert_equal NewsPublisher.catalog.keys.sort, NewsPublisher::NAMES_FA.keys.sort, "no Persian name for a publisher that doesn't exist"
  end

  test "a feed outside the catalogs reuses the publisher at its host, else gets its own" do
    zeit = create_feed(source: "germannews", name: "ZEIT ONLINE", url: Feed::GERMANNEWS_FEEDS["ZEIT ONLINE"][:url])
    extra = create_feed(source: "germannews", name: "ZEIT extra", url: "https://www.zeit.de/extra.rss")
    assert_equal zeit.publisher, extra.publisher

    other = create_feed(source: "australianews", name: "Neue Post", url: "https://news.example.au/rss")
    assert_equal [ "Neue Post", "news.example.au", "https://news.example.au", "AU", nil ],
                 other.publisher.then { |publisher| [ publisher.name, publisher.domain, publisher.url, publisher.country_code, publisher.name_fa ] }
  end

  test "cleans up the domain and country, and checks the country" do
    publisher = NewsPublisher.create!(name: "Example", domain: " WWW.Example.COM ", country_code: "de")
    assert_equal [ "example.com", "DE" ], [ publisher.domain, publisher.country_code ]
    assert_not NewsPublisher.new(name: "Bad", country_code: "XX").valid?
    assert_not NewsPublisher.new(name: "Example").valid?, "names are unique"
  end

  test "a publisher with feeds can't be deleted" do
    feed = create_feed
    assert_not feed.publisher.destroy
    assert NewsPublisher.exists?(feed.publisher.id)
  end

  test "the image allow-list holds every catalog domain" do
    assert_includes ArticleImageFetcher::ALLOWED_HOSTS, "zeit.de"
    assert_includes ArticleImageFetcher::ALLOWED_HOSTS, "www.abc.net.au"
  end
end
