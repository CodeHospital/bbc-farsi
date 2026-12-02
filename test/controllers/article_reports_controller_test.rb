require "test_helper"

class ArticleReportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    @article = create_article
  end

  teardown { Rails.cache = @original_cache }

  test "stores a solved report without anything identifying the reader" do
    assert_difference("ArticleReport.count") { report }
    assert_response :created
    stored = ArticleReport.last
    assert_equal [ "inaccurate", "wrong date", "open" ], [ stored.reason, stored.details, stored.status ]
    refute ArticleReport.column_names.any? { |name| name.match?(/ip|agent|visitor|session/) }
    assert_nil response.headers["Set-Cookie"]
  end

  test "rejects unsolved, forged, too fast, expired and wrong-article tokens" do
    assert_no_difference("ArticleReport.count") do
      report(solution: "x")
      assert_response :unprocessable_entity
      report(token: "forged")
      report(token: ReportGuard.token_for(create_article))
      report(age: 0.seconds)
      report(age: 13.hours)
      assert_response :unprocessable_entity
    end
  end

  test "a token works once" do
    token = ReportGuard.token_for(@article)
    report(token:)
    report(token:, ip: "203.0.113.9")
    assert_response :unprocessable_entity
    assert_equal 1, ArticleReport.count
  end

  test "a visitor's second report on the same article is not stored" do
    assert_difference("ArticleReport.count", 1) { 2.times { report } }
    assert_response :created
  end

  test "honeypot looks successful but stores nothing" do
    assert_no_difference("ArticleReport.count") { report(website: "spam") }
    assert_response :created
  end

  test "limits attempts per visitor" do
    (ReportGuard::ATTEMPTS_PER_VISITOR_PER_HOUR + 1).times { report(solution: "x") }
    assert_response :too_many_requests
    report(ip: "203.0.113.9")
    assert_response :created
  end

  test "unsolved requests do not use up the site limit, and the limit holds" do
    report(solution: "x")
    assert_nil Rails.cache.read("article_reports/site")
    Rails.cache.write("article_reports/site", ReportGuard::REPORTS_PER_SITE_PER_HOUR)
    report
    assert_response :too_many_requests
  end

  test "stops storing when an article has enough open reports" do
    ArticleReport::MAX_OPEN_PER_ARTICLE.times { ArticleReport.create!(article: @article, reason: "spam") }
    assert_no_difference("ArticleReport.count") { report }
  end

  test "rejects bad reasons, odd parameters, long details and archived articles" do
    assert_no_difference("ArticleReport.count") do
      report(reason: "nope")
      report(reason: [ "spam" ])
      report(details: "x" * 501)
      assert_response :unprocessable_entity
      @article.archive!
      report
      assert_response :not_found
    end
  end

  test "there is no page for crawlers to visit" do
    get "/report/#{@article.id}"
    assert_response :not_found
  end

  test "the Cloudflare header is trusted only from Cloudflare" do
    request_from = ->(ip) { ActionDispatch::TestRequest.create("REMOTE_ADDR" => ip, "HTTP_CF_CONNECTING_IP" => "198.51.100.7") }
    assert_equal "198.51.100.7", VisitorIp.for(request_from.("172.64.0.1"))
    assert_equal "203.0.113.5", VisitorIp.for(request_from.("203.0.113.5"))
    ipv6 = ActionDispatch::TestRequest.create("REMOTE_ADDR" => "2001:db8:1:2:3:4:5:6")
    assert_equal "2001:db8:1:2::", VisitorIp.for(ipv6)
  end

  test "article pages in both editions carry the form with a fresh token" do
    translation = create_translation(rewrite: create_rewrite(article: @article))
    [ news_path(id: translation.seo_param), news_path(id: translation.seo_param, lang: "en") ].each do |path|
      get path
      assert_response :success
      assert_select "form#report-form[action=?]", "/report/#{@article.id}"
    end
  end

  test "reviewers see, resolve and reopen reports; restricted editors do not" do
    stored = ArticleReport.create!(article: @article, reason: "spam", details: "<script>x</script>")
    log_in_as(create_editor_user(requires_edit_approval: true))
    get admin_article_reports_path
    assert_response :redirect

    reviewer = log_in_as
    get admin_article_reports_path
    assert_select "#report_#{stored.id} script", 0
    patch admin_article_report_path(stored), params: { status: "resolved" }
    assert_equal [ "resolved", reviewer ], [ stored.reload.status, stored.reviewer ]
    patch admin_article_report_path(stored), params: { status: "bogus" }
    assert_equal "resolved", stored.reload.status
  end

  private

  def report(token: nil, solution: nil, age: 10.seconds, ip: "203.0.113.1", **fields)
    token ||= travel_to(age.ago) { ReportGuard.token_for(@article) } unless age.zero?
    token ||= ReportGuard.token_for(@article)
    solution ||= solve(token)
    travel 5.seconds unless age.zero?
    post article_report_path(article_id: @article.id),
         params: { token:, solution:, reason: "inaccurate", details: "wrong date", website: "" }.merge(fields),
         headers: { "REMOTE_ADDR" => ip }
  ensure
    travel_back
  end

  def solve(token) = (0..).find { |number| ReportGuard.solved?(token, number) }
end
