# Makes the daily story zips, one per story bubble, each holding the pictures
# of its stories with their captions, and sends each to the admin bot for the
# admin to forward. A finished zip is on the front page even if sending fails.
# When to run: StoryAnimationSetting.
class StoryAnimationMaker
  class Error < StandardError; end

  # How long after the set time a missed run is still made.
  CATCH_UP = 6.hours
  # One sweep stops starting new zips after this; the next sweep continues.
  SWEEP_BUDGET = 10.minutes
  UPLOAD_TIMEOUT = 300 # seconds

  class << self
    # Seconds between zips, to stay under Telegram's message limit.
    attr_accessor :pause

    # Called every few minutes.
    def run_due(now: Time.current)
      due_at = StoryAnimationSetting.current.last_due_at(now)
      StoryAnimationRun.plan!(due_at) if now - due_at <= CATCH_UP
      make_pending
      StoryAnimation.remove_old_files
    end

    # One failing zip must not stop the others.
    def make_pending
      deadline = Time.current + SWEEP_BUDGET
      StoryAnimation.claimable.order(:id).each do |animation|
        break if Time.current > deadline
        next unless animation.claim!

        new(animation).call
        sleep pause if pause.positive?
      end
    end
  end
  self.pause = Rails.env.test? ? 0 : 3

  def initialize(animation)
    @animation = animation
  end

  def call
    build unless built?
    if @animation.file_key.nil?
      @animation.update!(status: "empty")
    else
      send_to_admin
      @animation.update!(status: "done", error_message: nil)
    end
  rescue StandardError => e
    Rails.logger.error "StoryAnimationMaker: zip #{@animation.id}: #{e.class}: #{e.message}"
    Sentry.capture_exception(e)
    @animation.update!(status: "failed", error_message: "#{e.class}: #{e.message}".truncate(1000))
  end

  private

  def built? = @animation.file_key.present? && @animation.zip_path.exist?

  def build
    stories = live_stories
    drawn = stories.filter_map { |story| (picture = StoryPicture.new(story).safely_ensure) && [ story, picture ] }
    raise Error, "no picture could be drawn" if drawn.empty? && stories.any?
    return if drawn.empty?

    pictures = drawn.map(&:last)
    key = "#{@animation.id}-#{SecureRandom.hex(8)}"
    FileUtils.mkdir_p(StoryAnimation.directory)
    entries = drawn.map { |story, picture| StoryZip::Entry.new(picture:, caption: StoryZip.caption(story)) }
    StoryZip.build(entries, StoryAnimation.directory.join("#{key}.zip"))
    FileUtils.cp(pictures.first, StoryAnimation.directory.join("#{key}.jpg"))
    @animation.update!(file_key: key, story_count: drawn.size, translation_ids: drawn.map { |story, _| story.id })
  end

  # Stories unpublished since the run was planned are left out.
  def live_stories
    by_id = Translation.where(id: @animation.translation_ids, archived: false).joins(:article).merge(Article.not_archived)
      .includes(article: { feed: :publisher }).index_by(&:id)
    by_id.values_at(*@animation.translation_ids).compact
  end

  def send_to_admin
    return if @animation.sent_at || !TelegramAdminBot.enabled?
    raise Error, "a story was unpublished; hidden from the site and not sent" if StoryAnimation.without_withdrawn([ @animation ]).empty?

    upload
    @animation.update!(sent_at: Time.current)
  end

  def caption
    helpers = ApplicationController.helpers
    day = helpers.jalali_date_string(@animation.story_animation_run.day)
    text = "🗂 #{@animation.name} | #{day} (#{helpers.to_persian_digits(@animation.story_count)} خبر)"
    text += " — بخش #{helpers.to_persian_digits("#{@animation.part}/#{@animation.total_parts}")}" if @animation.total_parts > 1
    text
  end

  # A plain request, because the bot gem's timeout is too short for uploads.
  # The copy gives the file a readable name in Telegram.
  def upload
    Dir.mktmpdir("story-zip") do |directory|
      named = File.join(directory, @animation.download_name)
      FileUtils.cp(@animation.zip_path, named)
      File.open(named) do |file|
        response = HTTParty.post("https://api.telegram.org/bot#{TelegramAdminBot.bot_token}/sendDocument",
                                 multipart: true, timeout: UPLOAD_TIMEOUT,
                                 body: { chat_id: TelegramAdminBot.chat_id, caption:, document: file })
        raise Error, "Telegram refused the zip: #{response.code} #{response.body.to_s.truncate(300)}" unless response.success?
      end
    end
  end
end
