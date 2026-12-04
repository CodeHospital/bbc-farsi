# How many times a story zip was downloaded on the site on one day (UTC).
# Visitors are not stored.
class StoryAnimationView < ApplicationRecord
  belongs_to :story_animation

  def self.record!(story_animation)
    row = create_or_find_by!(story_animation:, day: Date.current)
    where(id: row.id).update_all("count = count + 1")
  end
end
