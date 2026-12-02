require "test_helper"

class TagAliasTest < ActiveSupport::TestCase
  test "tagging with an old name gives the renamed tag, through several renames" do
    tag = Tag.create!(name_fa: "قدیم", name_en: "Old")
    tag.update!(name_fa: "میانه", name_en: "Middle")
    tag.update!(name_fa: "جدید", name_en: "New")

    assert_no_difference("Tag.count") do
      assert_equal tag, Tag.resolve(name_fa: "قدیم")
      assert_equal tag, Tag.resolve(name_en: "OLD")
      assert_equal tag, Tag.resolve(name_en: "middle")
    end
    assert_equal [ "جدید", "New" ], tag.reload.values_at(:name_fa, :name_en)
  end

  test "a retired name that is taken into use again stops being an alias" do
    tag = Tag.create!(name_en: "Old")
    tag.update!(name_en: "New")
    reused = Tag.create!(name_en: "Old")

    assert_equal reused, Tag.resolve(name_en: "old")
  end

  test "a cleared name is not filled back in" do
    tag = Tag.create!(name_fa: "ایران", name_en: "Wrong")
    tag.update!(name_en: nil)

    Tag.resolve(name_fa: "ایران", name_en: "Wrong")

    assert_nil tag.reload.name_en
  end

  test "backfill recovers renames from the version history" do
    PaperTrail.enabled = true
    tag = Tag.create!(name_en: "Old")
    tag.update!(name_en: "New")
    TagAlias.delete_all

    TagAlias.backfill_from_history!

    assert_equal tag, TagAlias.tag_for(:en, "Old")
  end
end
