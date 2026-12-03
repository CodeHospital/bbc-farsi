require "test_helper"

class ShortLinksTest < ActionDispatch::IntegrationTest
  setup do
    stub_request(:get, /bbc\.(com|co\.uk)/).to_return(body: "<html><head></head></html>")
    @article = create_article(attrs: { title: "Oil price rises", published_at: Time.current })
    @story = create_translation(rewrite: create_rewrite(article: @article), attrs: { translated_title: "بهای نفت" })
    @fa = ShortLink.code(@article.id, "fa")
    @en = ShortLink.code(@article.id, "en")
  end

  teardown do
    ENV.delete("APP_ROLE")
    restore_llmarkt_config
  end

  test "codes are hexadecimal and differ for every story and language" do
    codes = (1..300).flat_map { |id| ShortLink::LANGUAGES.map { |language| ShortLink.code(id, language) } }
    assert_equal codes, codes.uniq
    assert codes.all? { |code| code.match?(/\A[0-9a-f]+\z/) }
    assert_equal [ 300, "en" ], ShortLink.decode(ShortLink.code(300, "en").upcase)
  end

  test "each language's link opens its story with a social card" do
    { @fa => [ "/news/a-Oil-price-rises", "بهای نفت" ], @en => [ "/en/news/a-Oil-price-rises", "Oil price rises" ] }.each do |code, (path, title)|
      get "/l/#{code}?utm_source=x"
      assert_response :moved_permanently
      assert_redirected_to "http://www.example.com#{path}?utm_source=x"
      follow_redirect!
      assert_response :success
      assert_select "meta[property='og:title'][content*=?]", title
      assert_select ".share-short-link a[href=?]", "http://www.example.com/l/#{code}"
    end
  end

  test "unknown, archived and unpublished stories are not found" do
    get "/l/fffffffff"
    assert_response :not_found
    @story.archive!
    get "/l/#{@fa}"
    assert_response :not_found
    get "/l/#{@en}"
    assert_response :moved_permanently
    @article.archive!
    get "/l/#{@en}"
    assert_response :not_found
    get "/l/xyz"
    assert_response :not_found
  end

  test "an untranslated story shares its English link" do
    @story.destroy!
    get "/news/a-#{@article.slug}"
    assert_select ".share-short-link a[href$=?]", "/l/#{@en}"
  end

  test "the admin article page lists both links" do
    log_in_as
    get admin_article_path(@article)
    assert_select ".short-links a[href=?]", "/l/#{@fa}"
    assert_select ".short-links a[href=?]", "/l/#{@en}"
  end

  test "the short host redirects to the portal and serves nothing else" do
    split_hosts
    host! "l.khabarestan.com"
    get "/#{@fa}"
    assert_redirected_to "https://www.khabarestan.com/news/a-Oil-price-rises"
    get "/#{@en}"
    assert_redirected_to "https://www.khabarestan.com/en/news/a-Oil-price-rises"
    get "/fffffffff"
    assert_redirected_to "https://www.khabarestan.com/l/fffffffff"
    get "/"
    assert_redirected_to "https://www.khabarestan.com/"
    %w[/news /login /l/1 /tags].each do |path|
      get path
      assert_response :not_found
    end

    host! "www.khabarestan.com"
    get "/#{@fa}"
    assert_response :not_found
    get "/l/#{@fa}"
    assert_redirected_to "https://www.khabarestan.com/news/a-Oil-price-rises"
    get "/news/a-#{@article.slug}"
    assert_select ".share-short-link a[href=?]", "https://l.khabarestan.com/#{@fa}"

    ENV["APP_ROLE"] = "admin"
    host! "l.khabarestan.com"
    get "/#{@fa}"
    assert_response :not_found
  end

  test "without a short host, links use the portal" do
    split_hosts(short_base_url: nil)
    assert_equal "https://www.khabarestan.com/l/#{@fa}", ShortLink.url(@article.id, "fa")
  end

  private

  def split_hosts(short_base_url: "https://l.khabarestan.com")
    stub_llmarkt_config(app_base_url: "https://www.khabarestan.com")
    stub_split_hosts(admin_base_url: "https://admin.khabarestan.com", short_base_url:)
  end
end
