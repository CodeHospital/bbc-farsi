# Daily story zips: when they are made, the zips of each day, their downloads.
class Admin::StoryAnimationsController < Admin::BaseController
  include Pagy::Method
  include ServesStoryFiles

  before_action :require_admin!, only: %i[update retry settings]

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
