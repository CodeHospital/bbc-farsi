# Daily story zips: when they are made, the zips of each day, their downloads.
class Admin::StoryAnimationsController < Admin::BaseController
  include Pagy::Method
  include ServesStoryFiles

  before_action :require_admin!, only: %i[update retry resend regenerate regenerate_run make_now resend_run settings]

  VIEW_DAYS = 14

  def index
    @setting = StoryAnimationSetting.current
    load_lists
  end

  def settings
    @setting = StoryAnimationSetting.current
    if @setting.update(params.require(:story_animation_setting).permit(:send_time, :time_zone))
      redirect_to admin_story_animations_path, notice: "Zips will be made daily at #{@setting.send_time} (#{@setting.time_zone})."
    else
      load_lists
      render :index, status: :unprocessable_entity
    end
  end

  # Show on / hide from the front page.
  def update
    animation = StoryAnimation.find(params[:id])
    animation.update!(published: params[:published] == "1")
    Rails.cache.delete("story_animations/front_page")
    redirect_back fallback_location: admin_story_animations_path,
                  notice: animation.published? ? "Zip is on the site." : "Zip is hidden from the site."
  end

  def retry
    StoryAnimation.where(status: "failed").find(params[:id]).retry!
    redirect_back fallback_location: admin_story_animations_path, notice: "The zip will be tried again in a few minutes."
  end

  # Send one zip to the admin bot again.
  def resend
    StoryAnimation.where.not(status: "empty").find(params[:id]).resend!
    redirect_back fallback_location: admin_story_animations_path, notice: "The zip will be sent to the bot within a few minutes."
  end

  # Draw one zip's pictures and the zip again, then send it.
  def regenerate
    StoryAnimation.where.not(status: "empty").find(params[:id]).regenerate!
    redirect_back fallback_location: admin_story_animations_path,
                  notice: "The zip will be drawn again and sent to the bot within a few minutes."
  end

  # Draw every zip of one day again, then send them.
  def regenerate_run
    animations = StoryAnimationRun.find(params[:run_id]).story_animations.where.not(status: "empty")
    animations.each(&:regenerate!)
    redirect_back fallback_location: admin_story_animations_path,
                  notice: "#{helpers.pluralize(animations.size, 'zip')} will be drawn again and sent within a few minutes."
  end

  # Send every zip of one day to the admin bot again.
  def resend_run
    animations = StoryAnimationRun.find(params[:run_id]).story_animations.where.not(status: "empty")
    animations.each(&:resend!)
    redirect_back fallback_location: admin_story_animations_path,
                  notice: "#{helpers.pluralize(animations.size, 'zip')} will be sent to the bot within a few minutes."
  end

  # Make and send the zips for the news since the last set, now, instead of
  # waiting for the daily time. A day that already has zips keeps them.
  def make_now
    ends_at = Time.current
    day = (ends_at - StoryAnimationRun::NORMAL_LENGTH / 2).to_date
    if StoryAnimationRun.exists?(day:)
      redirect_to admin_story_animations_path, alert: "#{day.iso8601} already has zips. Use \"Send again\" on them."
    else
      StoryAnimationRun.plan!(ends_at)
      redirect_to admin_story_animations_path, notice: "Zips are planned; they will be made and sent within a few minutes."
    end
  end

  def download
    animation = StoryAnimation.with_file.find(params[:id])
    send_story_file(animation.zip_path, filename: animation.download_name)
  end

  def poster = send_story_file(StoryAnimation.with_file.find(params[:id]).poster_path)

  private

  def load_lists
    @pagy, @runs = pagy(StoryAnimationRun.order(ends_at: :desc).includes(:story_animations), limit: 7)
    @views = StoryAnimationView.where(story_animation_id: @runs.flat_map(&:story_animations).map(&:id)).group(:story_animation_id).sum(:count)
    counts = StoryAnimationView.where(day: (Date.current - VIEW_DAYS + 1)..).group(:day).sum(:count)
    @daily_views = (0...VIEW_DAYS).map { |ago| Date.current - ago }.map { |day| [ day, counts[day] || 0 ] }
  end
end
