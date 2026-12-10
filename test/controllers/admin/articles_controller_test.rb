require "test_helper"

class Admin::ArticlesControllerTest < ActionDispatch::IntegrationTest
  setup { log_in_as }

  test "lists articles with filter controls" do
    create_article
    get admin_articles_path
    assert_response :success
    assert_select "a[aria-pressed]" # toggle filter buttons render
  end

  test "filters by publisher, and the feed picker groups feeds by publisher with counts" do
    bbc_publisher = NewsPublisher.create!(name: "AAA Publisher")
    other_publisher = NewsPublisher.create!(name: "ZZZ Publisher")
    bbc_feed   = create_feed(name: "Tech", publisher: bbc_publisher)
    other_feed = create_feed(name: "World", publisher: other_publisher)
    bbc_article   = create_article(feed: bbc_feed)
    other_article = create_article(feed: other_feed)

    get admin_articles_path(publisher_id: bbc_publisher.id)
    assert_response :success
    assert_select "a[href=?]", admin_article_path(bbc_article)
    assert_select "a[href=?]", admin_article_path(other_article), count: 0
    assert_select "select[name=publisher_id] option[selected][value=?]", bbc_publisher.id.to_s, text: "AAA Publisher (1)"
    # Only the chosen publisher's feeds are offered.
    assert_select "select[name=feed_id] optgroup[label=?] option", "AAA Publisher", text: /Tech \(1\)/
    assert_select "select[name=feed_id] optgroup[label=?]", "ZZZ Publisher", count: 0
    assert_select "#active_article_filters a", text: /Publisher: AAA Publisher/
  end

  test "each row links to its publisher and feed as filters" do
    feed = create_feed(name: "Science")
    article = create_article(feed:)

    get admin_articles_path(hide_posted: "1")
    assert_select "a[href=?]", admin_articles_path(hide_posted: "1", feed_id: feed.id), text: "Science"
    assert_select "a[href=?]", admin_articles_path(hide_posted: "1", publisher_id: feed.publisher_id), text: feed.publisher.name
    assert_select "a[href=?]", admin_article_path(article)
  end

  test "filters by status" do
    pend = create_article(attrs: { status: "pending" })
    done = create_article(attrs: { status: "posted" })

    get admin_articles_path(status: "posted")
    assert_response :success
    assert_select "a[href=?]", admin_article_path(done)
    assert_select "a[href=?]", admin_article_path(pend), count: 0
  end

  test "filters by feed" do
    feed_a = create_feed(name: "Tech")
    feed_b = create_feed(name: "World")
    a = create_article(feed: feed_a)
    b = create_article(feed: feed_b)

    get admin_articles_path(feed_id: feed_b.id)
    assert_select "a[href=?]", admin_article_path(b)
    assert_select "a[href=?]", admin_article_path(a), count: 0
  end

  test "search matches title or description" do
    match = create_article(attrs: { title: "Quantum leap" })
    other = create_article(attrs: { title: "Sports day" })

    get admin_articles_path(q: "quantum")
    assert_select "a[href=?]", admin_article_path(match)
    assert_select "a[href=?]", admin_article_path(other), count: 0
  end

  test "english search finds articles by source title and description" do
    match_by_title = create_article(attrs: { title: "Climate summit begins" })
    match_by_desc  = create_article(attrs: { title: "Other article", description: "Climate change is discussed" })
    no_match       = create_article(attrs: { title: "Football results" })

    get admin_articles_path(q: "climate")
    assert_select "a[href=?]", admin_article_path(match_by_title)
    assert_select "a[href=?]", admin_article_path(match_by_desc)
    assert_select "a[href=?]", admin_article_path(no_match), count: 0
  end

  test "farsi search finds articles by translated title" do
    matching_article    = create_article(attrs: { title: "UK Economy" })
    non_matching_article = create_article(attrs: { title: "Sports news" })

    rewrite = create_rewrite(article: matching_article)
    create_translation(rewrite:, attrs: { translated_title: "اقتصاد بریتانیا در بحران" })

    get admin_articles_path(q: "اقتصاد")
    assert_select "a[href=?]", admin_article_path(matching_article)
    assert_select "a[href=?]", admin_article_path(non_matching_article), count: 0
  end

  test "search finds articles by their translation's description (body), listing each article once" do
    matching_article     = create_article(attrs: { title: "UK Economy" })
    non_matching_article = create_article(attrs: { title: "Sports news" })
    rewrite = create_rewrite(article: matching_article)
    create_translation(rewrite:, attrs: { translated_title: "خبر", translated_body: "**مالیات:** افزایش مالیات بر درآمد" })
    create_translation(rewrite:, attrs: { translated_title: "خبر دوم", translated_body: "مالیات و بودجه" })

    get admin_articles_path(q: "مالیات")
    assert_select "a[href=?]", admin_article_path(matching_article), count: 1
    assert_select "a[href=?]", admin_article_path(non_matching_article), count: 0
  end

  test "persian text in the article's own description is found too" do
    article = create_article(attrs: { title: "Iran news", description: "گزارش درباره اقتصاد" })

    get admin_articles_path(q: "اقتصاد")
    assert_select "a[href=?]", admin_article_path(article)
  end

  test "english text in a translation's body is found, and % is matched literally" do
    article = create_article(attrs: { title: "Markets" })
    create_translation(rewrite: create_rewrite(article:), attrs: { translated_body: "رشد ۵% در NASDAQ" })
    other_article = create_article(attrs: { title: "Other", description: "رشد ۵۰ واحد" })

    get admin_articles_path(q: "nasdaq")
    assert_select "a[href=?]", admin_article_path(article)

    get admin_articles_path(q: "۵%")
    assert_select "a[href=?]", admin_article_path(article)
    assert_select "a[href=?]", admin_article_path(other_article), count: 0
  end

  test "archived toggle reveals archived articles" do
    visible  = create_article
    archived = create_article(attrs: { archived: true })

    get admin_articles_path
    assert_select "a[href=?]", admin_article_path(visible)
    assert_select "a[href=?]", admin_article_path(archived), count: 0

    get admin_articles_path(archived: "1")
    assert_select "a[href=?]", admin_article_path(archived)
    assert_select "a[href=?]", admin_article_path(visible), count: 0
  end

  test "active status filter toggles off" do
    create_article(attrs: { status: "posted" })
    get admin_articles_path(status: "posted")
    assert_select "a[aria-pressed=true][href=?]", admin_articles_path
  end

  test "hide_posted filter excludes posted articles" do
    visible = create_article(attrs: { title: "Pending article", status: "pending" })
    posted  = create_article(attrs: { title: "Posted article",  status: "posted" })

    get admin_articles_path(hide_posted: "1")
    assert_select "a[href=?]", admin_article_path(visible)
    assert_select "a[href=?]", admin_article_path(posted), count: 0
  end

  test "posted article titles show strikethrough class" do
    create_article(attrs: { title: "Done article", status: "posted" })
    get admin_articles_path
    assert_select "a.posted-title", text: /Done article/
  end

  test "sorts by title ascending and descending" do
    create_article(attrs: { title: "Zeta story" })
    create_article(attrs: { title: "Alpha story" })

    get admin_articles_path(sort: "title", dir: "asc")
    assert_response :success
    assert_operator response.body.index("Alpha story"), :<, response.body.index("Zeta story")

    get admin_articles_path(sort: "title", dir: "desc")
    assert_operator response.body.index("Zeta story"), :<, response.body.index("Alpha story")
  end

  test "defaults to newest first" do
    older = create_article(attrs: { title: "Older article" })
    newer = create_article(attrs: { title: "Newer article" })
    older.update_column(:created_at, 2.days.ago)
    newer.update_column(:created_at, 1.hour.ago)

    get admin_articles_path
    assert_operator response.body.index("Newer article"), :<, response.body.index("Older article")
  end

  test "column headers are sortable and preserve active filters" do
    create_article(attrs: { status: "pending" })
    get admin_articles_path(status: "pending")
    assert_select "thead a[href*='sort=title']"
    assert_select "thead a[href*='sort=published']"
    assert_select "thead a[href*='status=pending']" # filter preserved in sort links
  end

  test "active sort column shows a direction indicator" do
    create_article(attrs: { title: "Test" })
    get admin_articles_path(sort: "title", dir: "asc")
    assert_select "thead a", text: /Title ▲/
  end

  test "show renders a prioritize button next to a pending task" do
    article = create_article
    rewrite = create_rewrite(article:, attrs: { status: "pending" })
    task = Task.create!(kind: "rewrite", status: "pending", target: rewrite, model: "qwen3:14b")

    get admin_article_path(article)

    assert_response :success
    assert_select "form[action=?]", prioritize_admin_task_path(task)
  end

  test "show does not render priority controls for a completed task" do
    article = create_article
    rewrite = create_rewrite(article:, attrs: { status: "completed" })
    task = Task.create!(kind: "rewrite", status: "completed", target: rewrite, model: "qwen3:14b")

    get admin_article_path(article)

    assert_response :success
    assert_select "form[action=?]", prioritize_admin_task_path(task), count: 0
  end

  test "show lists all tasks for the article with kind, status, and external job id" do
    article  = create_article
    rewrite  = create_rewrite(article:, attrs: { status: "completed" })
    task     = Task.create!(kind: "rewrite", status: "claimed", target: rewrite,
                             model: "qwen3:14b", external_job_id: "job-123")

    get admin_article_path(article)

    assert_response :success
    assert_select "a[href=?]", admin_task_path(task), text: "##{task.id}"
    assert_select "span.badge", text: "rewrite"
    assert_select "td", text: "job-123"
  end

  test "show renders a placeholder for tasks without an external job id" do
    article = create_article
    rewrite = create_rewrite(article:, attrs: { status: "pending" })
    Task.create!(kind: "rewrite", status: "pending", target: rewrite, model: "qwen3:14b")

    get admin_article_path(article)

    assert_response :success
    assert_select "td", text: "—", minimum: 1
  end

  test "show lists page views for the article with country and city" do
    article = create_article
    ArticleView.create!(article:, edition: "fa", country_name: "Iran", city_name: "Tehran", country_code: "IR")

    get admin_article_path(article)

    assert_response :success
    assert_select "td", text: "Tehran"
  end

  test "show says no views recorded yet when the article has none" do
    article = create_article

    get admin_article_path(article)

    assert_response :success
    assert_select "p.text-muted", text: "No views recorded yet."
  end

  test "show paginates page views" do
    article = create_article
    35.times { |i| ArticleView.create!(article:, edition: "fa", created_at: i.hours.ago) }

    get admin_article_path(article)
    assert_response :success
    assert_select "ul.pagination"

    get admin_article_path(article, page: 2)
    assert_response :success
  end

  test "bulk_rewrite creates a rewrite task for each selected article" do
    one = create_article
    two = create_article

    assert_difference -> { Task.where(kind: "rewrite").count }, 2 do
      post bulk_rewrite_admin_articles_path, params: { article_ids: [ one.id, two.id ] }
    end
    assert_response :redirect
  end

  test "bulk_rewrite with no selection redirects with an alert" do
    post bulk_rewrite_admin_articles_path, params: { article_ids: [] }
    assert_response :redirect
    follow_redirect!
    assert_select ".alert-danger"
  end

  test "bulk_rewrite without a rewrite prompt model redirects with an alert" do
    assign_prompt_models!(rewrite: nil)
    article = create_article

    assert_no_difference -> { Task.count } do
      post bulk_rewrite_admin_articles_path, params: { article_ids: [ article.id ] }
    end
    assert_response :redirect
    follow_redirect!
    assert_select ".alert-danger"
  end

  test "bulk_translate creates a translation task for each selected article, falling back to the original when no rewrite exists" do
    with_rewrite    = create_article
    create_rewrite(article: with_rewrite, attrs: { status: "completed" })
    without_rewrite = create_article

    assert_difference -> { Task.where(kind: "translate").count }, 2 do
      post bulk_translate_admin_articles_path, params: { article_ids: [ with_rewrite.id, without_rewrite.id ] }
    end
    assert_response :redirect
  end

  test "bulk_translate with no selection redirects with an alert" do
    post bulk_translate_admin_articles_path, params: { article_ids: [] }
    assert_response :redirect
    follow_redirect!
    assert_select ".alert-danger"
  end

  # ── AI bias/fact analysis ─────────────────────────────────────────────────

  def analyzed_attributes
    { bias_left_percent: 20, bias_center_percent: 70, bias_right_percent: 10,
      factual_percent: 85, speculative_percent: 15, analysis_reasoning: "Wire-style.", analysis_status: "completed" }
  end

  test "index and show display the analysis badges" do
    article = create_article(attrs: analyzed_attributes)

    get admin_articles_path
    assert_select "span.badge", text: "L 20%"

    get admin_article_path(article)
    assert_response :success
    assert_select "#article_analysis span.badge", text: "Spec 15%"
    assert_select "form[action=?]", update_analysis_admin_article_path(article)
  end

  test "analyze queues an analyze task for the article" do
    article = create_article

    assert_difference -> { Task.where(kind: "analyze", target: article).count }, 1 do
      post analyze_admin_article_path(article)
    end
    assert_equal "pending", article.reload.analysis_status
  end

  test "update_analysis saves admin-edited percentages" do
    article = create_article

    patch update_analysis_admin_article_path(article), params: { article: analyzed_attributes.except(:analysis_status).merge(bias_left_percent: 30, bias_center_percent: 60) }

    article.reload
    assert_equal [ 30, 60, 10 ], [ article.bias_left_percent, article.bias_center_percent, article.bias_right_percent ]
    assert_equal "completed", article.analysis_status
    assert_not_nil article.analyzed_at
  end

  test "update_analysis rejects splits that do not add up to 100" do
    article = create_article

    patch update_analysis_admin_article_path(article), params: { article: analyzed_attributes.except(:analysis_status).merge(bias_left_percent: 50) }
    follow_redirect!

    assert_select ".alert-danger", /must add up to 100/
    assert_nil article.reload.bias_left_percent
  end

  test "bulk_analyze and analyze_missing queue analyze tasks" do
    one = create_article
    two = create_article
    create_article(attrs: analyzed_attributes)

    assert_difference -> { Task.where(kind: "analyze").count }, 1 do
      post bulk_analyze_admin_articles_path, params: { article_ids: [ one.id ] }
    end
    assert_difference -> { Task.where(kind: "analyze").count }, 1 do
      post analyze_missing_admin_articles_path # only `two` is still unanalyzed
    end
    assert_equal "pending", two.reload.analysis_status
  end

  test "reanalyze_all queues low-priority analyze tasks for every non-archived article once" do
    unanalyzed_article = create_article
    analyzed_article   = create_article(attrs: analyzed_attributes)
    create_article(attrs: { archived: true })

    assert_difference -> { Task.where(kind: "analyze").count }, 2 do
      post reanalyze_all_admin_articles_path
    end
    assert_redirected_to admin_articles_path
    queued_tasks = Task.where(kind: "analyze")
    assert_equal [ analyzed_article.id, unanalyzed_article.id ].sort, queued_tasks.pluck(:target_id).sort
    assert queued_tasks.all? { |task| task.priority == ArticleAnalyzer::REANALYSIS_PRIORITY }
    assert_equal "pending", analyzed_article.reload.analysis_status

    # A second click while those tasks are still queued adds nothing.
    assert_no_difference -> { Task.where(kind: "analyze").count } do
      post reanalyze_all_admin_articles_path
    end
  end

  test "articles index shows the reanalyze all button to admins only" do
    get admin_articles_path
    assert_select "form[action=?]", reanalyze_all_admin_articles_path

    log_in_as(create_editor_user)
    get admin_articles_path
    assert_select "form[action=?]", reanalyze_all_admin_articles_path, 0
  end

  test "editors cannot reanalyze all articles" do
    create_article
    log_in_as(create_editor_user)

    assert_no_difference -> { Task.where(kind: "analyze").count } do
      post reanalyze_all_admin_articles_path
    end
    assert_redirected_to admin_root_path
  end

  test "show renders the edit history timeline with manual edits" do
    translation = create_translation(attrs: { translated_title: "قدیم" })
    editor      = create_editor_user
    PaperTrail.request(whodunnit: editor.id.to_s) { translation.update!(translated_title: "جدید") }

    get admin_article_path(translation.article)
    assert_response :success
    assert_select "#edit_history"
    assert_select "#edit_history strong", text: editor.username
    assert_select "#edit_history del.diff-delete", text: "قدیم"
    assert_select "#edit_history ins.diff-insert", text: "جدید"
  end

  test "analyze uses the analyze prompt's model" do
    assign_prompt_models!(analyze: "gemma3:27b")
    article = create_article

    post analyze_admin_article_path(article)
    task = Task.where(kind: "analyze", target: article).last
    assert_equal "gemma3:27b", task.model
  end

  test "multi_rewrite runs one rewrite per chosen model, ignoring the prompt models" do
    article = create_article

    assert_difference -> { Task.where(kind: "rewrite").count }, 2 do
      post multi_rewrite_admin_article_path(article), params: { targets: [ "llama3:70b", "gemma3:27b" ] }
    end
    tasks = Task.where(kind: "rewrite").order(:id).last(2)
    assert_equal %w[llama3:70b gemma3:27b], tasks.map(&:model)
    assert(tasks.all? { |task| task.requests.none? { |request| request["model"] } })
    assert(tasks.none?(&:chain_translate))
  end

  test "show lists llmondemand's models in the comparison panels" do
    article = create_article
    create_rewrite(article:, attrs: { status: "completed" })

    LlmModel.create!(name: "qwen3:14b", worker_count: 2)
    LlmModel.create!(name: "retired:7b", offered: false)

    get admin_article_path(article)
    assert_response :success
    assert_select "input[name='targets[]'][value='retired:7b']", count: 0
    assert_select "#rewriteTargets input[name='targets[]'][value='qwen3:14b']"
    assert_select "#translateTargets input[name='targets[]'][value='qwen3:14b']"
  end
end
