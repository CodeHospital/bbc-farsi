# Draws a story as a tall 9:16 picture: an empty band on top, the story itself
# in a 3:4 panel (lead image, category, Persian headline, teaser, publisher and
# site address), and below it a line naming the source and the site.
# Files live in storage/story_pictures and are kept for KEEP_FOR. A changed
# headline, text or lead image gets a new file.
class StoryPicture
  WIDTH  = 720
  HEIGHT = 1280 # 9:16
  CONTENT_HEIGHT = 960 # 3:4 at WIDTH
  TOP_PADDING = 200    # empty band above the panel; the source line fills what is left below
  MARGIN = 48
  CANVAS_COLOR = "#111111"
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
    fingerprint = Digest::SHA256.hexdigest([ "#{WIDTH}x#{HEIGHT}/#{CONTENT_HEIGHT}/panel-source-3", title, teaser, ArticleImageFetcher.stored_image_url(@article) ].join("\n"))[0, 16]
    self.class.directory.join("#{@translation.id}-#{fingerprint}.jpg")
  end

  def exist? = path.exist?

  # Removes the drawn file, so the next `ensure!` draws it again.
  def remove = FileUtils.rm_f(path)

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
    sheet = Vips::Image.black(WIDTH, HEIGHT, bands: 3).linear(0, rgb(CANVAS_COLOR)).cast(:uchar)
      .copy(interpretation: :srgb).bandjoin(255)
    sheet = sheet.composite2(panel, :over, x: 0, y: TOP_PADDING)
    # Source at the right (reading start), the publisher (us) at the left end.
    _, sheet = place(sheet, source_line, HEIGHT - 44, size: 22, color: "#d0d0d0", height: 40)
    _, sheet = place(sheet, "khabarestan.com", HEIGHT - 44, size: 22, color: "#d0d0d0", height: 40, align: :left)
    sheet.flatten.cast(:uchar)
  end

  # The 3:4 panel: photo, shade, category badge, headline, teaser and source.
  def panel
    canvas = background.composite2(shade, :over)
    bottom = CONTENT_HEIGHT - 52
    # Publisher (us) at the left end, the source at the right, on one line.
    source_top, canvas = place(canvas, helpers.source_name(@article.feed), bottom, size: 22, color: "#d0d0d0", height: 40)
    site_top, canvas = place(canvas, "khabarestan.com", bottom, size: 22, color: "#d0d0d0", height: 40, align: :left)
    bottom = [ source_top, site_top ].min
    bottom, canvas = place(canvas, teaser, bottom - 28, size: 28, color: "#eeeeee", height: 220) if teaser.present?
    bottom, canvas = place(canvas, title, bottom - 24, size: 42, color: "#ffffff", height: 260, weight: "Bold")
    _, canvas = place(canvas, helpers.category_name_fa(@article.feed&.category), bottom - 24, size: 24, color: "#ffffff",
                      height: 48, weight: "Bold", badge: category_color)
    canvas
  end

  def source_line = "منبع: #{helpers.source_name(@article.feed)}"

  def load_vips
    return if defined?(Vips)

    require "vips"
    Vips.concurrency_set(1)
    Vips.cache_set_max(0)
    Vips.block_untrusted(true)
  end

  # Draws text ending at `bottom`, right-aligned (the default) or at the left
  # margin; returns [top of the text, canvas].
  def place(canvas, text, bottom, size:, color:, height:, weight: "Regular", badge: nil, align: :right)
    return [ bottom, canvas ] if text.blank?

    block = text_block(text, size:, color:, height:, weight:)
    block = on_badge(block, badge) if badge
    top = bottom - block.height
    [ top, canvas.composite2(block, :over, x: align == :left ? MARGIN : WIDTH - MARGIN - block.width, y: top) ]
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

    thumbnail = Vips::Image.thumbnail_buffer(bytes, WIDTH, height: CONTENT_HEIGHT, crop: :centre).colourspace(:srgb)
    thumbnail = thumbnail.flatten if thumbnail.has_alpha?
    thumbnail.bandjoin(255).copy_memory
  rescue StandardError => e
    Rails.logger.warn "StoryPicture: no photo for article #{@article.id}: #{e.message}"
    nil
  end

  def plain_background
    Vips::Image.black(WIDTH, CONTENT_HEIGHT, bands: 3).linear(0, rgb(category_color)).cast(:uchar)
      .copy(interpretation: :srgb).bandjoin(255)
  end

  # Black that gets stronger towards the bottom, so white text stays readable.
  def shade
    rows = Vips::Image.xyz(WIDTH, CONTENT_HEIGHT)[1]
    alpha = ((rows - CONTENT_HEIGHT * 0.2) * (235.0 / (CONTENT_HEIGHT * 0.45)))
    alpha = (alpha > 235).ifthenelse(235, (alpha < 40).ifthenelse(40, alpha)).cast(:uchar)
    Vips::Image.black(WIDTH, CONTENT_HEIGHT, bands: 3).copy(interpretation: :srgb).bandjoin(alpha)
  end

  def rgb(hex) = hex.delete("#").scan(/../).map { |pair| pair.to_i(16).to_f }
end
