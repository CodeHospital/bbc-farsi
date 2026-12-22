# Draws a story as a tall picture (the look of the site's story viewer): lead
# image, category, Persian headline, teaser, publisher and site address.
# Files live in storage/story_pictures and are kept for KEEP_FOR. A changed
# headline, text or lead image gets a new file.
class StoryPicture
  WIDTH  = 600
  HEIGHT = 800
  MARGIN = 40
  KEEP_FOR = 3.days
  WINDOW = 24.hours
  BATCH_SIZE = 10
  # Larger photos are skipped rather than decoded (decompression bombs).
  MAX_SOURCE_PIXELS = 50_000_000
  FONT_DIRECTORY = Rails.root.join("lib/assets/fonts")

  class << self
    attr_writer :directory

    def directory = @directory || Rails.root.join("storage/story_pictures")

    # Draws the missing pictures of the last day's stories, then removes old
    # ones. Returns how many were drawn.
    def generate_pending(limit: BATCH_SIZE)
      now = Time.current
      missing = DailyStories.published_between(now - WINDOW, now).reject { |story| new(story).exist? }.first(limit)
      drawn = missing.count { |story| new(story).safely_ensure }
      prune
      drawn
    end

    def prune
      Dir.glob(directory.join("*").to_s).each do |file|
        File.delete(file) if File.mtime(file) < KEEP_FOR.ago
      rescue Errno::ENOENT
        nil # another process removed it
      end
    end
  end

  def initialize(translation)
    @translation = translation
    @article = translation.article
  end

  def path
    fingerprint = Digest::SHA256.hexdigest([ "#{WIDTH}x#{HEIGHT}", title, teaser, ArticleImageFetcher.stored_image_url(@article) ].join("\n"))[0, 16]
    self.class.directory.join("#{@translation.id}-#{fingerprint}.jpg")
  end

  def exist? = path.exist?

  # Path of the picture, drawing it first if needed.
  def ensure!
    return path if exist?

    FileUtils.mkdir_p(path.dirname)
    # Written under another name first, so a half-written file is never used.
    partial = path.dirname.join("#{path.basename('.jpg')}-#{SecureRandom.hex(4)}.part.jpg")
    draw.jpegsave(partial.to_s, Q: 88)
    File.rename(partial, path)
    path
  end

  # One story that can't be drawn must not stop the others.
  def safely_ensure
    ensure!
  rescue StandardError => e
    Rails.logger.error "StoryPicture: translation #{@translation.id}: #{e.class}: #{e.message}"
    Sentry.capture_exception(e)
    nil
  end

  private

  def title  = @translation.translated_title.to_s.squish.truncate(160, separator: " ")
  def teaser = helpers.story_page_text(@translation, length: 220)
  def category_color = helpers.category_color(@article.feed&.category)
  def helpers = ApplicationController.helpers

  def draw
    load_vips
    canvas = background.composite2(shade, :over)
    bottom = HEIGHT - 50
    bottom, canvas = place(canvas, "khabarestan.com  ·  #{helpers.source_name(@article.feed)}", bottom, size: 18, color: "#d0d0d0", height: 34)
    bottom, canvas = place(canvas, teaser, bottom - 20, size: 24, color: "#eeeeee", height: 150) if teaser.present?
    bottom, canvas = place(canvas, title, bottom - 20, size: 36, color: "#ffffff", height: 200, weight: "Bold")
    _, canvas = place(canvas, helpers.category_name_fa(@article.feed&.category), bottom - 20, size: 21, color: "#ffffff",
                      height: 40, weight: "Bold", badge: category_color)
    canvas.flatten.cast(:uchar)
  end

  def load_vips
    return if defined?(Vips)

    require "vips"
    Vips.concurrency_set(1)
    Vips.cache_set_max(0)
    Vips.block_untrusted(true)
  end

  # Draws right-aligned text ending at `bottom`; returns [top of the text, canvas].
  def place(canvas, text, bottom, size:, color:, height:, weight: "Regular", badge: nil)
    return [ bottom, canvas ] if text.blank?

    block = text_block(text, size:, color:, height:, weight:)
    block = on_badge(block, badge) if badge
    top = bottom - block.height
    [ top, canvas.composite2(block, :over, x: WIDTH - MARGIN - block.width, y: top) ]
  end

  # Pango shapes and wraps the Persian text. Too tall for its space → smaller.
  def text_block(text, size:, color:, height:, weight:)
    markup = %(<span foreground="#{color}">#{CGI.escapeHTML(text)}</span>)
    block = nil
    5.times do |attempt|
      block = Vips::Image.text(markup, font: "Vazirmatn #{weight} #{(size * 0.9**attempt).round}",
                               fontfile: FONT_DIRECTORY.join("Vazirmatn-#{weight}.ttf").to_s,
                               width: WIDTH - 2 * MARGIN, spacing: 4, dpi: 72, rgba: true)
      break if block.height <= height
    end
    block.height > height ? block.crop(0, 0, block.width, height) : block
  end

  def on_badge(block, color)
    padding = 14
    Vips::Image.black(block.width + 2 * padding, block.height + 2 * padding, bands: 3)
      .linear(0, rgb(color)).cast(:uchar).copy(interpretation: :srgb)
      .bandjoin(255).composite2(block, :over, x: padding, y: padding)
  end

  def background = photo || plain_background

  def photo
    image_uri = ArticleImageDownload.safe_uri(@article)
    bytes = image_uri && ArticleImageDownload.fetch(image_uri)&.bytes
    return unless bytes

    source = Vips::Image.new_from_buffer(bytes, "")
    return if source.width * source.height > MAX_SOURCE_PIXELS

    thumbnail = Vips::Image.thumbnail_buffer(bytes, WIDTH, height: HEIGHT, crop: :centre).colourspace(:srgb)
    thumbnail = thumbnail.flatten if thumbnail.has_alpha?
    thumbnail.bandjoin(255).copy_memory
  rescue StandardError => e
    Rails.logger.warn "StoryPicture: no photo for article #{@article.id}: #{e.message}"
    nil
  end

  def plain_background
    Vips::Image.black(WIDTH, HEIGHT, bands: 3).linear(0, rgb(category_color)).cast(:uchar)
      .copy(interpretation: :srgb).bandjoin(255)
  end

  # Black that gets stronger towards the bottom, so white text stays readable.
  def shade
    rows = Vips::Image.xyz(WIDTH, HEIGHT)[1]
    alpha = ((rows - HEIGHT * 0.2) * (235.0 / (HEIGHT * 0.45)))
    alpha = (alpha > 235).ifthenelse(235, (alpha < 40).ifthenelse(40, alpha)).cast(:uchar)
    Vips::Image.black(WIDTH, HEIGHT, bands: 3).copy(interpretation: :srgb).bandjoin(alpha)
  end

  def rgb(hex) = hex.delete("#").scan(/../).map { |pair| pair.to_i(16).to_f }
end
