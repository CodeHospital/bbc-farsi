require "test_helper"

class Admin::PublishersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @feed = create_feed(source: "bbc")
    @publisher = @feed.publisher
  end

  test "the list shows each publisher's hashtags, feeds and articles, and flags a missing Persian name" do
    log_in_as
    create_article(feed: @feed)
    unnamed = NewsPublisher.create!(name: "Example News", country_code: "FR")
    get admin_publishers_path

    assert_select "#publisher_#{@publisher.id}" do
      assert_select ".hashtag-preview", "#بی‌بی‌سی #انگلیس"
      assert_select ".hashtag-preview", "#BBC_News #United_Kingdom"
      assert_select "a[href=?]", admin_feeds_path(publisher_id: @publisher.id, enabled: "all"), "1"
    end
    assert_select "#publisher_#{unnamed.id}[data-search-text*=?]", "missing-persian"
    assert_select "#publisher_#{unnamed.id}", /No Persian name/
    assert_select "button[data-table-filter-term-param=?]", "country-fr"
  end

  test "a publisher's page shows its tags and its feeds, with their controls" do
    log_in_as
    get admin_publisher_path(@publisher)

    assert_select "h2", "BBC News"
    assert_select ".hashtag-preview", /#بی‌بی‌سی #انگلیس/
    assert_select "tr#feed_#{@feed.id}"
    assert_select "a[href=?]", new_admin_feed_path(publisher_id: @publisher.id)
    assert_select "form[action=?]", admin_publisher_path(@publisher), 0, "can't delete a publisher with feeds"
  end

  test "disabling a feed on its publisher's page keeps the row" do
    log_in_as
    patch toggle_admin_feed_path(@feed, enabled: "all", publisher_id: @publisher.id), as: :turbo_stream
    assert_not @feed.reload.enabled?
    assert_match %(action="replace"), response.body
  end

  test "a feed added from a publisher's page starts with that publisher" do
    log_in_as
    other = NewsPublisher.create!(name: "Other", name_fa: "دیگری", country_code: "DE")
    get new_admin_feed_path(publisher_id: other.id)
    assert_select "select[name=?] option[selected][value=?]", "feed[publisher_id]", other.id.to_s
    assert_select "option[data-hashtags=?]", "#دیگری #آلمان"
    assert_select ".breadcrumb", /Other/
  end

  test "an admin adds, edits and deletes publishers" do
    log_in_as
    post admin_publishers_path, params: { news_publisher: { name: "Example News", name_fa: "اگزمپل", domain: "example.com", country_code: "FR" } }
    added = NewsPublisher.find_by!(name: "Example News")
    assert_redirected_to admin_publisher_path(added)

    get edit_admin_publisher_path(@publisher)
    assert_select ".hashtag-preview", "#بی‌بی‌سی #انگلیس"
    patch admin_publisher_path(@publisher), params: { news_publisher: { name_fa: "بی‌بی‌سی جهانی" } }
    assert_equal "بی‌بی‌سی جهانی", @publisher.reload.name_fa
    patch admin_publisher_path(@publisher), params: { news_publisher: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "h2", "Edit BBC News", "the heading keeps the saved name"

    delete admin_publisher_path(@publisher)
    assert NewsPublisher.exists?(@publisher.id), "still has a feed"
    delete admin_publisher_path(added)
    assert_not NewsPublisher.exists?(added.id)
  end

  test "a feed's publisher is chosen on the feed form, and the feed list filters by it" do
    log_in_as
    other = NewsPublisher.create!(name: "Other")
    get edit_admin_feed_path(@feed)
    assert_select "select[name=?] option", "feed[publisher_id]", minimum: 2

    patch admin_feed_path(@feed), params: { feed: { publisher_id: other.id } }
    assert_equal other, @feed.reload.publisher
    create_feed(source: "bbc", name: "Still BBC")
    get admin_feeds_path(publisher_id: other.id, enabled: "all")
    assert_select "tr.feed-row", 1
    assert_select "tr#feed_#{@feed.id} a[href=?]", admin_publisher_path(other)
  end

  test "editors can't change publishers" do
    log_in_as(create_editor_user)
    patch admin_publisher_path(@publisher), params: { news_publisher: { name: "Changed" } }
    assert_equal "BBC News", @publisher.reload.name
  end
end
