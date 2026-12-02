# A bilingual article tag. Every tag has a Persian (`name_fa`) and an English
# (`name_en`) name; AI tagging may create a tag with only one of them, which an
# admin/editor then completes on the Tags admin page. The public portal shows
# each tag in the edition's language and skips tags without a name in it.
#
# Every feed has one too (Feed#default_tag), attached to each article taken
# from that feed; it is an ordinary tag in every other respect.
#
# Renaming keeps the old name as a TagAlias, so tagging with it later gives the
# current tag instead of recreating the old one.
class Tag < ApplicationRecord
  has_paper_trail

  has_many :article_tags, dependent: :destroy
  has_many :articles, through: :article_tags
  has_many :feeds, dependent: :nullify
  has_many :aliases, class_name: "TagAlias", dependent: :delete_all

  after_save :track_names

  normalizes :name_fa, :name_en, with: ->(name) { name.to_s.strip.delete_prefix("#").squish.presence }

  validates :name_fa, uniqueness: true, allow_nil: true
  validates :name_en, uniqueness: { case_sensitive: false }, allow_nil: true
  validate :has_a_name

  scope :missing_translation, -> { where(name_fa: nil).or(where(name_en: nil)) }
  scope :alphabetical, -> { order(Arel.sql("COALESCE(name_fa, name_en)")) }

  # Persian characters (Arabic script blocks, incl. presentation forms).
  PERSIAN_SCRIPT = /[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿]/

  # The tag currently using this name (English case-insensitively), or nil.
  def self.named(language, name)
    return if name.blank?

    language.to_s == "en" ? where("LOWER(name_en) = ?", name.downcase).first : find_by(name_fa: name)
  end

  # Finds the tag matching either name (current names first, then retired ones)
  # or creates it, filling in a missing name on an existing tag. Returns nil
  # when both names are blank.
  def self.resolve(name_fa: nil, name_en: nil)
    candidate = new(name_fa:, name_en:)
    return if candidate.name_fa.nil? && candidate.name_en.nil?

    existing_tag = named(:fa, candidate.name_fa) || named(:en, candidate.name_en) ||
                   TagAlias.tag_for(:fa, candidate.name_fa) || TagAlias.tag_for(:en, candidate.name_en)
    return create!(name_fa: candidate.name_fa, name_en: candidate.name_en) unless existing_tag

    existing_tag.complete_names(name_fa: candidate.name_fa, name_en: candidate.name_en)
    existing_tag
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid => error
    # Lost a race with a concurrent create of the same name — use the winner.
    Sentry.capture_exception(error)
    find_by(name_fa: candidate.name_fa) || where("LOWER(name_en) = ?", candidate.name_en.to_s.downcase).first || raise
  end

  # Fills in missing names, skipping any that another tag owns or that has been
  # retired.
  def complete_names(name_fa:, name_en:)
    { fa: name_fa, en: name_en }.each do |language, name|
      next if self["name_#{language}"] || name.nil?
      next if self.class.named(language, name) || TagAlias.tag_for(language, name)

      self["name_#{language}"] = name
    end
    save! if changed?
  end

  # The other tag already using one of this tag's (unsaved) names, or nil.
  def name_owners
    TagAlias::LANGUAGES.filter_map { |language| self.class.named(language, self["name_#{language}"]) }
      .uniq.reject { |owner| owner.id == id }
  end

  # Folds this tag into `target`: its articles, feeds and old names move there,
  # its current names are retired, and it is deleted.
  def merge_into!(target)
    transaction do
      article_tags.where.not(article_id: target.article_tags.select(:article_id)).find_each do |article_tag|
        article_tag.update!(tag: target)
      end
      feeds.find_each { |feed| feed.update!(tag: target) }
      aliases.update_all(tag_id: target.id)
      retired_names = { fa: name_fa_in_database, en: name_en_in_database }
      reload.destroy!
      retired_names.each { |language, name| TagAlias.retire!(target, language, name) }
    end
  end

  # The name for a portal edition ("fa"/"en"); nil when not translated yet.
  def name_for(language) = language.to_s == "en" ? name_en : name_fa

  # URL segment of the public tag page: id plus an ASCII slug of the English
  # name ("12-french-politics"), or just the id. ASCII-only so links stay clean
  # when shared (percent-encoded Persian breaks in some chat apps).
  def seo_param = [ id, name_en.to_s.parameterize.presence ].compact.join("-")

  # Both names for admin screens, e.g. "ایران / Iran".
  def display_name = [ name_fa, name_en ].compact.join(" / ")

  def missing_translation? = name_fa.nil? || name_en.nil?

  private

  def track_names
    TagAlias::LANGUAGES.each do |language|
      attribute = "name_#{language}"
      next unless saved_change_to_attribute?(attribute)

      old_name, new_name = saved_change_to_attribute(attribute)
      TagAlias.release!(language, new_name)
      TagAlias.retire!(self, language, old_name)
    end
  end

  def has_a_name
    errors.add(:base, "A tag needs a Persian or an English name.") if name_fa.nil? && name_en.nil?
  end
end
