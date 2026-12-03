# Public story videos: the file, its still picture, and play counting.
class StoryAnimationsController < ApplicationController
  include ServesStoryVideos

  # Counting a play needs no cookie or session.
  skip_forgery_protection only: :view
  BOT_PATTERN = /bot|crawl|spider|slurp|preview|headless|curl|wget|python/i

  def video  = serve(:video_path)
  def poster = serve(:poster_path)

  # POST, so crawlers following links never reach it. One play per visitor,
  # video and day; the visitor is only a keyed hash in the cache.
  def view
    response.set_header("Cache-Control", "no-store")
    animation = StoryAnimation.find_by(id: params[:id])
    return head(:not_found) unless animation&.visible?

    StoryAnimationView.record!(animation) if countable?(animation)
    head :no_content
  end

  private

  # The random key in the address stops people walking through old videos.
  def serve(path_method)
    animation = StoryAnimation.find_by(id: params[:id], file_key: params[:key].to_s)
    return head(:not_found) unless animation&.visible?

    expires_in 10.minutes, public: true
    send_story_file(animation.public_send(path_method))
  end

  def countable?(animation)
    return false if request.user_agent.blank? || request.user_agent.match?(BOT_PATTERN)

    visitor = OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "story-video:#{VisitorIp.for(request)}")
    Rails.cache.write("story_animation_views/#{animation.id}/#{Date.current}/#{visitor}", 1, expires_in: 1.day, unless_exist: true)
  end
end
