# One story zip: the pictures of a story bubble's stories from one run (a very
# busy bubble has several parts). Rows made before zips hold an MP4 instead;
# those are no longer shown, and their files are removed like the others.
# Made and sent by StoryAnimationMaker, shown on the front page while
# `published`. `translation_ids` are fixed when the run is planned.
class StoryAnimation < ApplicationRecord
  belongs_to :story_animation_run
  has_many :story_animation_views, dependent: :delete_all

  STATUSES = %w[pending running done empty failed].freeze
  MAX_ATTEMPTS = 3
  STALE_AFTER = 1.hour
  RETRY_WINDOW = 1.day
  STORIES_PER_PART = 50
  # Files are removed after this; the rows and their views stay.
  KEEP_FILES_FOR = 30.days
  FRONT_PAGE_CACHE = 1.minute

  validates :status, inclusion: { in: STATUSES }

  scope :with_file, -> { where.not(file_key: nil) }
  scope :claimable, ->(now = Time.current) {
    open_rows = where("attempts < ?", MAX_ATTEMPTS).where(created_at: (now - RETRY_WINDOW)..)
    open_rows.where(status: %w[pending failed]).or(open_rows.where(status: "running").where("claimed_at < ?", now - STALE_AFTER))
  }

  class << self
    attr_writer :directory

    def directory = @directory || Rails.root.join("storage/story_videos")

    # The newest day's zips that visitors may see.
    def front_page
      ids = Rails.cache.fetch("story_animations/front_page", expires_in: FRONT_PAGE_CACHE) do
        newest_run_id = with_file.where(published: true).joins(:story_animation_run)
          .order("story_animation_runs.ends_at DESC").pick(:story_animation_run_id)
        without_withdrawn(with_file.where(published: true, story_animation_run_id: newest_run_id).order(:position, :part).select(&:zip?)).map(&:id)
      end
      animations = where(id: ids).order(:position, :part).to_a
      assign_current_feeds(animations)
      animations
    end

    # Hands each feed bubble its feed (one query), so the page shows the feed's
    # current Persian name even for zips planned under an older English name.
    def assign_current_feeds(animations)
      feeds_by_bubble_key = Feed.includes(:publisher).where(id: animations.map(&:bubble_key).grep(/\A\d+\z/)).index_by { |feed| feed.id.to_s }
      animations.each { |animation| animation.feed = feeds_by_bubble_key[animation.bubble_key] }
    end

    # Drops zips showing a story that has been unpublished since.
    def without_withdrawn(animations)
      story_ids = animations.flat_map(&:translation_ids).uniq
      live_ids = Translation.where(id: story_ids, archived: false).joins(:article).merge(Article.not_archived).ids.to_set
      animations.reject { |animation| animation.hidden_stories?(live_ids) }
    end

    def remove_old_files
      with_file.where(created_at: ..KEEP_FILES_FOR.ago).find_each do |animation|
        [ animation.zip_path, animation.old_video_path, animation.poster_path ].each { |path| FileUtils.rm_f(path) }
        animation.update!(file_key: nil)
      end
    end
  end

  # Takes the work for this process; false when someone else has it.
  def claim!
    now = Time.current
    claimed = self.class.claimable(now).where(id:)
      .update_all([ "status = 'running', attempts = attempts + 1, claimed_at = ?, updated_at = ?", now, now ]) == 1
    reload if claimed
    claimed
  end

  # Draws the pictures and the zip again (an admin's request, e.g. after a
  # layout change or a text fix) and sends it to the admin bot. The next sweep
  # of StoryAnimationMaker does the work; until then the zip is off the site.
  def regenerate!
    [ zip_path, old_video_path, poster_path ].each { |path| FileUtils.rm_f(path) } if file_key
    Translation.where(id: translation_ids).includes(:article).find_each { |story| StoryPicture.new(story).remove }
    update!(file_key: nil, status: "pending", attempts: 0, error_message: nil, sent_at: nil, created_at: Time.current)
    Rails.cache.delete("story_animations/front_page")
  end

  def retry! = update!(status: "pending", attempts: 0, error_message: nil, created_at: Time.current)

  # Sends the finished zip to the admin bot again (an admin's request). The
  # next sweep of StoryAnimationMaker does it; a missing zip file is made again.
  def resend! = update!(status: "pending", attempts: 0, error_message: nil, sent_at: nil, created_at: Time.current)

  def visible? = file_key.present? && published? && zip? && self.class.without_withdrawn([ self ]).any?

  def hidden_stories?(live_ids) = (translation_ids - live_ids.to_a).any?

  def zip? = zip_path.file?
  def zip_path = self.class.directory.join("#{file_key}.zip")
  def old_video_path = self.class.directory.join("#{file_key}.mp4")
  def poster_path = self.class.directory.join("#{file_key}.jpg")

  # Set by `front_page`; without it the name stored when the run was planned shows.
  attr_writer :feed

  def display_name = @feed ? DailyStories.bubble_name(@feed) : name

  def title = total_parts > 1 ? "#{display_name} (#{part}/#{total_parts})" : display_name

  # Name for a saved file, e.g. khabarestan-2026-12-02-3.zip.
  def download_name
    suffix = total_parts > 1 ? "-#{part}" : ""
    "khabarestan-#{story_animation_run.day.iso8601}-#{position + 1}#{suffix}.zip"
  end
end
