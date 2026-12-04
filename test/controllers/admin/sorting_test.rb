require "test_helper"

# Every admin list can be sorted: long, paginated lists on the server
# (?sort=&dir=, see SortableList), lists shown whole in the browser
# (sortable-table, see ApplicationHelper#sortable_header).
class Admin::SortingTest < ActionDispatch::IntegrationTest
  setup { log_in_as }

  test "tags sort by either name or article count, in both directions" do
    alpha = Tag.create!(name_fa: "الف", name_en: "Alpha")
    beta = Tag.create!(name_fa: "ب", name_en: "Beta")
    ArticleTag.create!(article: create_article, tag: alpha)
    @tags = [ alpha, beta ] # the article also gets its feed's tag; ignore it

    assert_equal [ alpha, beta ], tag_rows(sort: "english", dir: "asc")
    assert_equal [ beta, alpha ], tag_rows(sort: "english", dir: "desc")
    assert_equal [ beta, alpha ], tag_rows(sort: "articles", dir: "asc")
    assert_equal [ alpha, beta ], tag_rows, "most used first by default"
    assert_select "th a[href*=?]", "sort=persian"
  end

  test "reports sort by article, reason and date" do
    older = ArticleReport.create!(article: create_article(attrs: { title: "Zebra" }), reason: "spam", edition: "fa", created_at: 2.days.ago)
    newer = ArticleReport.create!(article: create_article(attrs: { title: "Apple" }), reason: "inaccurate", edition: "en")

    get admin_article_reports_path(sort: "article", dir: "asc")
    assert_equal %w[Apple Zebra], row_texts("tbody tr td:first-child")
    get admin_article_reports_path(sort: "article", dir: "desc")
    assert_equal %w[Zebra Apple], row_texts("tbody tr td:first-child")
    get admin_article_reports_path(sort: "reported", dir: "asc")
    assert_equal %w[Zebra Apple], row_texts("tbody tr td:first-child")
    get admin_article_reports_path
    assert_equal %w[Apple Zebra], row_texts("tbody tr td:first-child"), "newest first by default"
  end

  test "the activity log sorts by any column" do
    create_feed(name: "Logged")
    %w[time actor model event record].each do |column|
      get admin_activity_logs_path(sort: column, dir: "asc")
      assert_response :success, column
    end
    assert_select "th a[href*=?]", "sort=model"
  end

  test "pending edits sort by any column in both tabs, and an unknown column falls back" do
    %w[pending approved].each do |status|
      %w[record author time reviewer reviewed nonsense].each do |column|
        get admin_pending_edits_path(status:, sort: column, dir: "asc")
        assert_response :success, "#{status} #{column}"
      end
    end
  end

  test "a crafted sort parameter never reaches the SQL" do
    get admin_tags_path(sort: "name_fa; DROP TABLE tags", dir: "sideways")
    assert_response :success
    assert Tag.table_exists?
  end

  test "lists shown on one page have click-to-sort headers" do
    ArticleView.create!(article: create_article, edition: "fa", country_name: "Iran", country_code: "IR")
    [ admin_users_path, admin_prompts_path, admin_publishers_path, admin_analytics_path, admin_root_path ].each do |path|
      get path
      assert_response :success, path
      assert_select "table[data-controller=sortable-table] th[data-action=?]", "click->sortable-table#sort", { minimum: 1 }, path
    end
    SkipPhrase.create!(phrase: "sorting-test-phrase", match_field: "title")
    get admin_skip_phrases_path
    assert_select "table[data-controller=sortable-table] th[data-action]", minimum: 3
  end

  private

  def tag_rows(**params)
    get admin_tags_path(**params)
    ids = css_select("tbody form[id^=edit_tag_]").map { |form| form["id"].delete_prefix("edit_tag_").to_i }
    ids.filter_map { |id| @tags.find { |tag| tag.id == id } }
  end

  def row_texts(selector) = css_select(selector).map { |cell| cell.text.strip }
end
