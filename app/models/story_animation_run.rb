# One day's set of story videos and the time range they cover.
class StoryAnimationRun < ApplicationRecord
  has_many :story_animations, -> { order(:position, :part) }, dependent: :destroy

  # A run continues where the last one ended, so changing the time of day
  # neither skips nor repeats stories. After a long gap it covers one day.
  NORMAL_LENGTH = 24.hours
  MAX_LENGTH = 48.hours

  # The run ending at `ends_at`, with a row for each video it needs. The day is
  # the date in the middle of a normal run: midnight belongs to the day before.
  def self.plan!(ends_at)
    run = create_or_find_by!(day: (ends_at - NORMAL_LENGTH / 2).to_date) do |new_run|
      new_run.assign_attributes(starts_at: start_for(ends_at), ends_at:)
    end
    run.plan!
    run
  end

  def self.start_for(ends_at)
    previous_end = where(ends_at: (ends_at - MAX_LENGTH)...ends_at).maximum(:ends_at)
    previous_end || ends_at - NORMAL_LENGTH
  end

  def plan!
    with_lock do
      next if planned_at

      DailyStories.bubbles(starts_at, ends_at).each_with_index do |bubble, position|
        parts = bubble.stories.each_slice(StoryAnimation::STORIES_PER_PART).to_a
        parts.each_with_index do |stories, index|
          story_animations.create!(bubble_key: bubble.key, name: bubble.name, position:, part: index + 1,
                                   total_parts: parts.size, translation_ids: stories.map(&:id))
        end
      end
      update!(planned_at: Time.current)
    end
  end
end
