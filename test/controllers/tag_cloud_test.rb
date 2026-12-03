require "test_helper"

class TagCloudTest < ActionDispatch::IntegrationTest
  setup do
    @iran = Tag.create!(name_fa: "ایران", name_en: "Iran")
    @oil = Tag.create!(name_fa: "نفت", name_en: "Oil")
    3.times { publish(@iran) }
    publish(@oil)
  end

  test "shows both editions, with busier tags bigger and linked to their pages" do
    get news_tags_path
    assert_response :success
    assert_select ".tag-cloud a.level-5[href=?]", news_tag_path(id: @iran.seo_param), /ایران\s+۳/
    assert_select ".tag-cloud a.level-1[href=?]", news_tag_path(id: @oil.seo_param), /نفت/

    get news_tags_path(lang: "en")
    assert_select ".tag-cloud a[href=?]", news_tag_path(id: @iran.seo_param, lang: "en"), /Iran\s+3/
  end

  test "leaves out feed tags, unused tags, unnamed tags and archived stories" do
    Tag.create!(name_fa: "بی‌خبر", name_en: "Unused")
    publish(Tag.create!(name_en: "English only"))
    publish(Tag.create!(name_fa: "بایگانی", name_en: "Archived")).archive!

    get news_tags_path

    assert_select ".tag-cloud li", 2
  end

  test "works with no tags" do
    ArticleTag.delete_all
    get news_tags_path
    assert_response :success
    assert_select ".tag-cloud", 0
    assert_select "meta[name=robots][content=?]", "noindex, follow"
  end

  test "is linked from the footer and the sitemap" do
    get root_path
    assert_select "footer a[href=?]", news_tags_path
    get sitemap_path
    assert_includes response.body, news_tags_url
  end

  private

  def publish(tag)
    article = create_article(attrs: { published_at: Time.current })
    article.tags << tag
    create_translation(rewrite: create_rewrite(article:), attrs: { translated_title: "خبر #{article.id}" })
    article
  end
end
