# A retired tag name, pointing at the tag that replaced it. Because it points
# at the tag (not at another name), it keeps working through later renames.
class TagAlias < ApplicationRecord
  LANGUAGES = %w[fa en].freeze

  belongs_to :tag

  validates :language, inclusion: { in: LANGUAGES }
  validates :name, presence: true, uniqueness: { scope: :language }

  # English names match case-insensitively, so they are stored downcased.
  def self.key(language, name) = language.to_s == "en" ? name.to_s.downcase : name.to_s

  def self.tag_for(language, name)
    name && find_by(language: language.to_s, name: key(language, name))&.tag
  end

  # Points a retired name at `tag`. Does nothing for a name some tag still uses.
  def self.retire!(tag, language, name)
    return if name.blank? || Tag.named(language, name)

    find_or_initialize_by(language: language.to_s, name: key(language, name)).update!(tag: tag)
  end

  # A name that is in use again is no longer retired.
  def self.release!(language, name)
    where(language: language.to_s, name: key(language, name)).delete_all if name.present?
  end

  # Records the renames found in the version history, oldest first, for tags
  # that still exist.
  def self.backfill_from_history!
    PaperTrail::Version.where(item_type: "Tag", event: "update").order(:id).find_each do |version|
      tag = Tag.find_by(id: version.item_id) or next

      LANGUAGES.each do |language|
        old_name, _new_name = version.changeset&.[]("name_#{language}")
        retire!(tag, language, old_name)
      end
    end
  end
end
