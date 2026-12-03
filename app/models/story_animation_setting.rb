# When the daily story videos are made (one row, edited by admins).
class StoryAnimationSetting < ApplicationRecord
  has_paper_trail

  TIME_ZONES = %w[Asia/Tehran UTC Europe/London Europe/Berlin America/New_York America/Los_Angeles].freeze

  validates :send_time, format: { with: /\A([01]\d|2[0-3]):[0-5]\d\z/, message: "must be a time like 00:00" }
  validates :time_zone, inclusion: { in: TIME_ZONES }

  def self.current = order(:id).first || new

  # The latest moment at or before `now` when the videos should have been made.
  def last_due_at(now = Time.current)
    local_now = now.in_time_zone(time_zone)
    hour, minute = send_time.split(":").map(&:to_i)
    due_at = local_now.change(hour:, min: minute)
    due_at > local_now ? (local_now - 1.day).change(hour:, min: minute) : due_at
  end
end
