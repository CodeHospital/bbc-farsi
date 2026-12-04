require "test_helper"

class Admin::PublishersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @feed = create_feed(source: "bbc")
    @publisher = @feed.publisher
  end

  test "an admin lists, adds, edits and deletes publishers" do
    log_in_as
    get admin_publishers_path
    assert_select "#publisher_#{@publisher.id}", /BBC News/

    post admin_publishers_path, params: { news_publisher: { name: "Example News", name_fa: "اگزمپل", domain: "example.com", country_code: "FR" } }
    assert_redirected_to admin_publishers_path
    added = NewsPublisher.find_by!(name: "Example News")

    patch admin_publisher_path(@publisher), params: { news_publisher: { name_fa: "بی‌بی‌سی جهانی" } }
    assert_equal "بی‌بی‌سی جهانی", @publisher.reload.name_fa
    patch admin_publisher_path(@publisher), params: { news_publisher: { name: "" } }
    assert_response :unprocessable_entity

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
    get admin_feeds_path(publisher_id: other.id, enabled: "all")
    assert_response :success
  end

  test "editors can't change publishers" do
    log_in_as(create_editor_user)
    patch admin_publisher_path(@publisher), params: { news_publisher: { name: "Changed" } }
    assert_equal "BBC News", @publisher.reload.name
  end
end
