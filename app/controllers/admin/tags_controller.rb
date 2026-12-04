# Bilingual article tags: list, search, add, rename (Persian and English
# names), merge and delete. Renaming keeps the old name pointing at the tag (see
# TagAlias). Deleting a tag removes it from every article.
class Admin::TagsController < Admin::BaseController
  include Pagy::Method

  before_action :require_tag_editor!, except: :index
  before_action :set_tag, only: %i[update destroy]

  include SortableList

  SORT_COLUMNS = {
    "persian" => "LOWER(COALESCE(tags.name_fa, ''))", "english" => "LOWER(COALESCE(tags.name_en, ''))",
    "articles" => "COUNT(article_tags.id)"
  }.freeze

  def index
    tags = Tag.left_joins(:article_tags)
              .select("tags.*, COUNT(article_tags.id) AS articles_count")
              .group("tags.id")
    if params[:q].present?
      search_pattern = "%#{params[:q].strip.downcase}%"
      tags = tags.where("LOWER(tags.name_fa) LIKE ? OR LOWER(tags.name_en) LIKE ?", search_pattern, search_pattern)
    end
    tags = tags.missing_translation if params[:missing] == "1"
    @missing_translation_count = Tag.missing_translation.count
    @pagy, @tags = pagy(tags.order(sort_order(SORT_COLUMNS, default: "articles", tiebreak: "COALESCE(tags.name_fa, tags.name_en), tags.id")))
    @new_tag = Tag.new
  end

  def create
    @new_tag = Tag.new(tag_params)
    if @new_tag.save
      redirect_to admin_tags_path, notice: "Tag “#{@new_tag.display_name}” added."
    else
      redirect_to admin_tags_path, alert: @new_tag.errors.full_messages.to_sentence
    end
  end

  def update
    @tag.assign_attributes(tag_params)
    return merge if params[:merge] == "1" && @tag.name_owners.any?

    if @tag.save
      redirect_back fallback_location: admin_tags_path, notice: "Tag “#{@tag.display_name}” updated."
    else
      redirect_back fallback_location: admin_tags_path, alert: @tag.errors.full_messages.to_sentence
    end
  end

  def destroy
    @tag.destroy!
    redirect_back fallback_location: admin_tags_path, notice: "Tag “#{@tag.display_name}” deleted from every article."
  end

  private

  # Renaming to a name another tag owns, with "merge" ticked.
  def merge
    owners = @tag.name_owners
    if owners.many?
      return redirect_back fallback_location: admin_tags_path,
                           alert: "Those names belong to two different tags. Merge one name at a time."
    end

    target = owners.first
    new_names = { name_fa: @tag.name_fa, name_en: @tag.name_en }
    @tag.restore_attributes
    old_name = @tag.display_name
    Tag.transaction do
      @tag.merge_into!(target)
      target.complete_names(**new_names)
    end
    redirect_back fallback_location: admin_tags_path, notice: "Tag “#{old_name}” merged into “#{target.display_name}”."
  end


  def set_tag = @tag = Tag.find(params[:id])
  def tag_params = params.require(:tag).permit(:name_fa, :name_en)
end
