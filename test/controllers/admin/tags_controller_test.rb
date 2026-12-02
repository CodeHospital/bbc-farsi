require "test_helper"

class Admin::TagsControllerTest < ActionDispatch::IntegrationTest
  test "admin lists, filters, adds, renames and deletes tags" do
    log_in_as
    complete_tag = Tag.create!(name_fa: "ایران", name_en: "Iran")
    persian_only = Tag.create!(name_fa: "اقتصاد")
    create_article.tags << complete_tag

    get admin_tags_path
    assert_response :success
    assert_select "#tag_#{complete_tag.id}"
    assert_select "#tag_#{persian_only.id}.table-warning"

    get admin_tags_path(missing: "1")
    assert_select "#tag_#{complete_tag.id}", 0
    assert_select "#tag_#{persian_only.id}"

    post admin_tags_path, params: { tag: { name_fa: "نفت", name_en: "Oil" } }
    assert Tag.exists?(name_fa: "نفت", name_en: "Oil")

    patch admin_tag_path(persian_only), params: { tag: { name_fa: "اقتصاد", name_en: "Economy" } }
    assert_equal "Economy", persian_only.reload.name_en

    patch admin_tag_path(persian_only), params: { tag: { name_fa: "", name_en: "" } }
    assert_match(/Persian or an English name/, flash[:alert])

    assert_difference("ArticleTag.count", -1) { delete admin_tag_path(complete_tag) }
    refute Tag.exists?(complete_tag.id)
  end

  test "an unrestricted editor can edit tags" do
    log_in_as(create_editor_user)
    tag = Tag.create!(name_fa: "ایران")

    patch admin_tag_path(tag), params: { tag: { name_fa: "ایران", name_en: "Iran" } }

    assert_equal "Iran", tag.reload.name_en
  end

  test "an editor whose edits need approval can view but not change tags" do
    log_in_as(create_editor_user(requires_edit_approval: true))
    tag = Tag.create!(name_fa: "ایران")

    get admin_tags_path
    assert_response :success
    assert_select "form#edit_tag_#{tag.id}", 0

    patch admin_tag_path(tag), params: { tag: { name_en: "Iran" } }
    assert_nil tag.reload.name_en
    assert_equal "You don't have permission to edit tags.", flash[:alert]
  end

  test "merging moves articles to the existing tag and retires the wrong name" do
    log_in_as
    correct = Tag.create!(name_fa: "ایران", name_en: "Iran")
    wrong = Tag.create!(name_en: "Irann")
    article = create_article
    article.tags << wrong

    patch admin_tag_path(wrong), params: { tag: { name_fa: "", name_en: "Iran" }, merge: "1" }

    refute Tag.exists?(wrong.id)
    assert_includes article.reload.tags, correct
    assert_equal correct, Tag.resolve(name_en: "Irann")
  end

  test "renaming to a taken name without merge changes nothing" do
    log_in_as
    Tag.create!(name_en: "Iran")
    wrong = Tag.create!(name_en: "Irann")

    patch admin_tag_path(wrong), params: { tag: { name_en: "Iran" } }

    assert_equal "Irann", wrong.reload.name_en
  end

  test "a used tag links to its Persian and English pages, an unused one does not" do
    log_in_as
    used = Tag.create!(name_fa: "ایران", name_en: "Iran")
    persian_only = Tag.create!(name_fa: "اقتصاد")
    unused = Tag.create!(name_en: "Unused")
    create_article.tags << [ used, persian_only ]

    get admin_tags_path

    [ used, persian_only ].each do |tag|
      [ news_tag_path(id: tag.seo_param), news_tag_path(id: tag.seo_param, lang: "en") ].each do |path|
        assert_select "#tag_#{tag.id} a[href=?]", path, 1
      end
    end
    assert_select "#tag_#{unused.id} a", 0

    get news_tag_path(id: persian_only.seo_param, lang: "en")
    assert_response :success
  end

  test "tag links use the public site when the admin has its own domain" do
    stub_llmarkt_config(app_base_url: "https://www.example.test")
    stub_split_hosts(admin_base_url: "https://admin.example.test")
    host! "admin.example.test"
    https!
    log_in_as
    tag = Tag.create!(name_en: "Iran")
    create_article.tags << tag

    get admin_tags_path

    assert_select "#tag_#{tag.id} a[href=?]", "https://www.example.test/tag/#{tag.seo_param}"
    assert_select "#tag_#{tag.id} a[href=?]", "https://www.example.test/en/tag/#{tag.seo_param}"
  ensure
    restore_llmarkt_config
  end
end
