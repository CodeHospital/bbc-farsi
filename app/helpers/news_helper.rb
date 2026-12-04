module NewsHelper
  JALALI_MONTH_NAMES_FA = %w[
    فروردین اردیبهشت خرداد تیر مرداد شهریور
    مهر آبان آذر دی بهمن اسفند
  ].freeze

  # Canonical category order — BBC's original 7 plus the NYT topical sections
  # (nav/homepage/sidebar all derive their category list and order from this).
  CATEGORY_NAMES_FA = {
    "top"        => "خبر فوری",
    "world"      => "جهان",
    "us"         => "آمریکا",
    "uk"         => "بریتانیا",
    "politics"   => "سیاست",
    "business"   => "اقتصاد",
    "technology" => "فناوری",
    "science"    => "علم و محیط زیست",
    "health"     => "سلامت",
    "sports"     => "ورزش",
    "arts"       => "هنر و فرهنگ",
    "style"      => "سبک زندگی",
    "travel"     => "سفر",
    "education"  => "آموزش",
    "climate"    => "اقلیم",
    "opinion"    => "دیدگاه",
    "local"      => "اخبار محلی"
  }.freeze

  # English labels for the original-language edition, in the same canonical order.
  CATEGORY_NAMES_EN = {
    "top"        => "Breaking",
    "world"      => "World",
    "us"         => "U.S.",
    "uk"         => "UK",
    "politics"   => "Politics",
    "business"   => "Business",
    "technology" => "Technology",
    "science"    => "Science & Environment",
    "health"     => "Health",
    "sports"     => "Sports",
    "arts"       => "Arts",
    "style"      => "Style",
    "travel"     => "Travel",
    "education"  => "Education",
    "climate"    => "Climate",
    "opinion"    => "Opinion",
    "local"      => "Local"
  }.freeze

  # Publisher metadata per Feed#source, used for the "read original" link and
  # article structured data so both stay correct for non-BBC feeds (e.g. NYT).
  # Only single-publisher sources belong here; a feed from a source that mixes
  # publishers answers for itself via Feed#publisher_info (see #publisher_info).
  SOURCE_INFO = {
    "bbc"       => { name: "BBC News", domain: "bbc.com", url: "https://www.bbc.com/news" },
    "nyt"       => { name: "The New York Times", domain: "nytimes.com", url: "https://www.nytimes.com" },
    "adhocnews" => { name: "Ad Hoc News", domain: "ad-hoc-news.de", url: "https://www.ad-hoc-news.de" },
    "heise"     => { name: "heise online", domain: "heise.de", url: "https://www.heise.de" },
    "france24"  => { name: "France 24", domain: "france24.com", url: "https://www.france24.com" },
    "lemonde"   => { name: "Le Monde", domain: "lemonde.fr", url: "https://www.lemonde.fr" },
    "lefigaro"  => { name: "Le Figaro", domain: "lefigaro.fr", url: "https://www.lefigaro.fr" }
  }.freeze

  # Per-category accent colors — the signature tagDiv "Newspaper" look, where
  # each section/label is colour-coded. Falls back to the global red accent.
  CATEGORY_COLORS = {
    "top"        => "#dd3333",
    "world"      => "#4caf50",
    "us"         => "#34495e",
    "uk"         => "#1abc9c",
    "politics"   => "#95a5a6",
    "business"   => "#e67e22",
    "technology" => "#2980b9",
    "science"    => "#8e44ad",
    "health"     => "#e84393",
    "sports"     => "#f39c12",
    "arts"       => "#6c5ce7",
    "style"      => "#d63384",
    "travel"     => "#00b894",
    "education"  => "#0f4c81",
    "climate"    => "#27ae60",
    "opinion"    => "#636e72",
    "local"      => "#16a085"
  }.freeze

  # UI chrome strings per edition (kept here rather than in I18n yml so the whole
  # bilingual surface of the public site lives in one place).
  UI_STRINGS = {
    "fa" => {
      site_name:    "خبرستان",
      tagline:      "بازنویسی و ترجمهٔ خودکار اخبار جهان به فارسی.",
      home:         "خانه",
      latest_news:  "آخرین اخبار",
      categories:   "دسته‌بندی‌ها",
      menu_more:    "بیشتر",
      feeds:        "منابع خبری",
      posted_stories: "خواندنی‌ها",
      story_zips:   "تصویرهای خبرهای روز",
      story_zip_download: "دانلود %{count} تصویر",
      close:        "بستن",
      previous:     "قبلی",
      next:         "بعدی",
      read_story:   "خواندن خبر کامل",
      sections:     "دسته‌ها",
      follow:       "دنبال کنید",
      terms_title:  "شرایط استفاده",
      privacy_title: "حریم خصوصی",
      more:         "بیشتر ›",
      report_label: "گزارش این خبر",
      report_inaccurate: "اطلاعات نادرست",
      report_translation: "ترجمهٔ نادرست",
      report_offensive: "محتوای توهین‌آمیز یا زیان‌بار",
      report_spam: "هرزنامه یا گمراه‌کننده",
      report_copyright: "نقض حق نشر",
      report_other: "دلیل دیگر",
      report_details: "توضیح (اختیاری). اطلاعات شخصی ننویسید.",
      report_send: "ارسال گزارش ناشناس",
      report_working: "در حال ارسال…",
      report_thanks: "سپاس. ویراستاران بررسی می‌کنند.",
      report_limit: "گزارش‌های زیادی فرستاده شده است. بعداً دوباره تلاش کنید.",
      report_error: "گزارش فرستاده نشد. صفحه را دوباره بارگذاری و تلاش کنید.",
      report_noscript: "برای ارسال گزارش، جاوااسکریپت را فعال کنید.",
      tags_label:   "برچسب‌ها:",
      analysis_title:       "تحلیل خبر اصلی",
      analysis_note:        "برآورد خودکار هوش مصنوعی از متن اصلی خبر؛ ممکن است دقیق نباشد.",
      analysis_leaning:     "گرایش سیاسی",
      analysis_left:        "چپ",
      analysis_center:      "میانه",
      analysis_right:       "راست",
      analysis_nature:      "نوع محتوا",
      analysis_factual:     "واقعیت",
      analysis_speculative: "گمانه‌زنی",
      read_source:  "مشاهدهٔ خبر اصلی در %{domain} ↗",
      empty_title:  "هنوز خبری برای نمایش وجود ندارد.",
      empty_body:   "به محض آماده‌شدن ترجمه‌ها، اینجا نمایش داده می‌شوند.",
      empty_cat:      "خبر دیگری در این دسته نیست.",
      search_placeholder: "جستجو در اخبار…",
      search_label:   "جستجو",
      search_title:   "نتایج جستجو",
      search_results: "نتیجه برای",
      search_empty:   "نتیجه‌ای یافت نشد.",
      tag_cloud_title: "ابر برچسب‌ها",
      tag_cloud_description: "پرکاربردترین برچسب‌های خبرهای خبرستان.",
      tag_cloud_hint: "برچسب بزرگ‌تر یعنی خبرهای بیشتر.",
      tag_cloud_empty: "هنوز برچسبی نیست.",
      tag_title:      "برچسب: %{tag}",
      tag_results:    "خبر با این برچسب",
      tag_empty:      "خبری با این برچسب منتشر نشده است.",
      tag_description: "همهٔ خبرهای دارای برچسب «%{tag}» در خبرستان.",
      switch_label:   "English",
      not_found_title:  "این خبر پیدا نشد!",
      not_found_body:   "شاید لینک اشتباه بود یا این خبر دیگر منتشر نیست. نگران نباشید، خبرهای تازه همین نزدیکی‌ها منتظرتان هستند.",
      not_found_home:   "بازگشت به خانه",
      not_found_search: "جستجوی خبر دیگر",
      skip_to_content:  "پرش به محتوا",
      share_label:      "اشتراک‌گذاری:",
      copy_link:        "کپی پیوند",
      link_copied:      "پیوند کپی شد ✓",
      rss_title:        "خبرخوان آخرین اخبار",
      category_description: "آخرین اخبار دستهٔ «%{category}» — ترجمه و بازنویسی خودکار خبرهای جهان به فارسی."
    },
    "en" => {
      site_name:    "Khabarestan",
      tagline:      "Automatic rewriting and translation of world news into Persian.",
      home:         "Home",
      latest_news:  "Latest News",
      categories:   "Categories",
      menu_more:    "More",
      feeds:        "News sources",
      posted_stories: "Spotlight",
      story_zips:   "Daily story pictures",
      story_zip_download: "Download %{count} pictures",
      close:        "Close",
      previous:     "Previous",
      next:         "Next",
      read_story:   "Read the full story",
      sections:     "Sections",
      follow:       "Follow",
      terms_title:  "Terms of Use",
      privacy_title: "Privacy Policy",
      more:         "More ›",
      report_label: "Report this article",
      report_inaccurate: "Inaccurate information",
      report_translation: "Wrong translation",
      report_offensive: "Offensive or harmful",
      report_spam: "Spam or misleading",
      report_copyright: "Copyright problem",
      report_other: "Something else",
      report_details: "Details (optional). Please leave out personal information.",
      report_send: "Send anonymous report",
      report_working: "Sending…",
      report_thanks: "Thank you. Our editors will take a look.",
      report_limit: "Too many reports. Please try again later.",
      report_error: "Not sent. Please reload the page and try again.",
      report_noscript: "Please turn on JavaScript to send a report.",
      tags_label:   "Tags:",
      analysis_title:       "Analysis of the original story",
      analysis_note:        "An automatic AI estimate based on the original text; it may be inaccurate.",
      analysis_leaning:     "Political leaning",
      analysis_left:        "Left",
      analysis_center:      "Center",
      analysis_right:       "Right",
      analysis_nature:      "Content",
      analysis_factual:     "Factual",
      analysis_speculative: "Speculative",
      read_source:  "Read the original on %{domain} ↗",
      empty_title:  "There is no news to show yet.",
      empty_body:   "Stories will appear here as soon as translations are ready.",
      empty_cat:          "No other stories in this category.",
      search_placeholder: "Search news…",
      search_label:       "Search",
      search_title:       "Search results",
      search_results:     "results for",
      search_empty:       "No results found.",
      tag_cloud_title: "Tag cloud",
      tag_cloud_description: "The most used tags on Khabarestan stories.",
      tag_cloud_hint: "Bigger tags have more stories.",
      tag_cloud_empty: "No tags yet.",
      tag_title:      "Tag: %{tag}",
      tag_results:    "stories with this tag",
      tag_empty:      "No published stories have this tag yet.",
      tag_description: "All Khabarestan stories tagged “%{tag}”.",
      switch_label:       "فارسی",
      not_found_title:  "Story not found!",
      not_found_body:   "The link might be off, or this story isn't published anymore. Don't worry — plenty of fresh news is waiting nearby.",
      not_found_home:   "Back to homepage",
      not_found_search: "Search for something else",
      skip_to_content:  "Skip to content",
      share_label:      "Share:",
      copy_link:        "Copy link",
      link_copied:      "Link copied ✓",
      rss_title:        "Latest news feed",
      category_description: "Latest %{category} news — automatically rewritten and translated into Persian and English."
    }
  }.freeze

  # ── Edition (language) ──────────────────────────────────────────────────────

  # The active edition; `@news_lang` is set by NewsController#set_news_lang.
  def news_lang = (@news_lang.presence || "fa")
  def english_edition? = news_lang == "en"

  # Contact address for the legal pages (credential `contact_email`); nil hides it.
  def legal_contact_email = AppCredentials.fetch(:contact_email)

  # A UI chrome string for the active edition.
  def news_ui(key) = UI_STRINGS.fetch(news_lang, UI_STRINGS["fa"]).fetch(key)

  # The analyzer's reasoning in the edition's language as [text, language].
  # The Persian edition falls back to the English reasoning when the Persian
  # one is missing (articles analyzed before farsi_reasoning existed).
  def analysis_reasoning_for(article)
    persian_reasoning = article.analysis_reasoning_fa.presence
    return [ persian_reasoning, "fa" ] if !english_edition? && persian_reasoning

    english_reasoning = article.analysis_reasoning.presence
    english_reasoning ? [ english_reasoning, "en" ] : [ persian_reasoning, "fa" ]
  end

  # Analysis bar segments narrower than this (in percent) show their label
  # only as a tooltip. Wider ones show the label, and the percent too when
  # it fits (decided by CSS, see .analysis-segment-label).
  ANALYSIS_LABEL_MIN_PERCENT = 10

  # The segments of one analysis bar: [[css modifier, label, percent], ...],
  # leaving out zero-percent parts.
  def analysis_bar_segments(article, kind)
    segments =
      if kind == :leaning
        [ [ "left",   news_ui(:analysis_left),   article.bias_left_percent ],
          [ "center", news_ui(:analysis_center), article.bias_center_percent ],
          [ "right",  news_ui(:analysis_right),  article.bias_right_percent ] ]
      else
        [ [ "factual",     news_ui(:analysis_factual),     article.factual_percent ],
          [ "speculative", news_ui(:analysis_speculative), article.speculative_percent ] ]
      end
    segments.select { |_modifier, _label, percent| percent.to_i.positive? }
  end

  # Edition-aware link to the homepage (/ for Farsi, /en for English).
  def home_path = english_edition? ? en_root_path : root_path
  def home_url  = english_edition? ? en_root_url  : root_url

  # Where the language toggle should point: the current page in the other
  # edition, preserving any query params except `lang` (now a URL segment, not
  # a query param).
  def lang_switch_url
    query = request.query_parameters.to_query
    if english_edition?
      # Strip the /en prefix to get the Farsi equivalent path.
      path = request.path.delete_prefix("/en")
      path = "/" if path.blank?
      query.present? ? "#{path}?#{query}" : path
    else
      # Prepend /en to the current path to get the English equivalent.
      path = "/en#{request.path}"
      query.present? ? "#{path}?#{query}" : path
    end
  end

  # ── Edition-aware content accessors ─────────────────────────────────────────
  # In the English edition a "story" displays its original BBC article fields;
  # in Persian it displays the translation/refinement.

  def story_title(story)
    english_edition? ? story.article.title.presence || story.translated_title
                     : story.translated_title
  end

  def story_body(story)
    english_edition? ? story.article.description.to_s
                     : story.translated_body.to_s
  end

  def category_name(category)
    english_edition? ? (CATEGORY_NAMES_EN[category.to_s] || category.to_s)
                     : category_name_fa(category)
  end

  def category_name_fa(category)
    CATEGORY_NAMES_FA[category.to_s] || category.to_s
  end

  # Publisher name/domain/url for a feed. A feed from a multi-publisher source
  # (German News) names its own publisher; everything else is identified by its
  # `source`, falling back to the raw source code for a newly added one.
  def publisher_info(feed)
    feed&.publisher_info || SOURCE_INFO[feed&.source] ||
      { name: feed&.source.to_s, domain: "", url: "" }
  end

  def source_name(feed)   = publisher_info(feed)[:name]

  # The feed's name as shown in stories: the Persian name on the Persian
  # edition when one is set, otherwise the feed's own name.
  def feed_display_name(feed)
    (english_edition? ? nil : feed.name_fa.presence) || feed.name
  end
  def source_domain(feed) = publisher_info(feed)[:domain]
  def source_url(feed)    = publisher_info(feed)[:url]

  # "Read the original on <domain>" link text, localized and feed-aware.
  def read_source_label(feed) = format(news_ui(:read_source), domain: source_domain(feed))

  # Accent colour for a category (used to colour labels and section headers).
  def category_color(category) = CATEGORY_COLORS[category.to_s] || "#dd3333"

  # Inline `--cat` custom-property style so a card/section adopts its category
  # colour without a per-category CSS class explosion.
  def category_style(category) = "--cat: #{category_color(category)}"

  # [slug, name] pairs in canonical order (localized), for the navigation menu.
  def nav_categories
    names = english_edition? ? CATEGORY_NAMES_EN : CATEGORY_NAMES_FA
    CATEGORY_NAMES_FA.keys.map { |slug| [ slug, names[slug] || slug ] }
  end

  # Number of categories shown directly in the top bar; every other category
  # goes in the "More" dropdown so the bar stays short.
  PRIMARY_NAV_COUNT = 5
  # The primary categories are the ones with the most news in this window.
  PRIMARY_NAV_WINDOW = 30.days

  def primary_nav_categories
    labels_by_slug = nav_categories.to_h
    primary_nav_slugs.map { |slug| [ slug, labels_by_slug[slug] ] }
  end

  def overflow_nav_categories
    primary_slugs = primary_nav_slugs
    nav_categories.reject { |slug, _| primary_slugs.include?(slug) }
  end

  # Slugs of the PRIMARY_NAV_COUNT categories with the most stories published
  # in the last PRIMARY_NAV_WINDOW, busiest first. Ties (and categories with no
  # recent news) keep the canonical order. Computed from the page's story pool.
  def primary_nav_slugs
    @primary_nav_slugs ||= begin
      cutoff = PRIMARY_NAV_WINDOW.ago
      stories_per_category = Array(@all_stories)
        .select { |story| story_time(story) >= cutoff }
        .filter_map { |story| story.article.feed&.category }
        .tally
      canonical_order = CATEGORY_NAMES_FA.keys
      canonical_order
        .sort_by { |slug| [ -stories_per_category.fetch(slug, 0), canonical_order.index(slug) ] }
        .first(PRIMARY_NAV_COUNT)
    end
  end

  # Short avatar text for a feed profile: an all-caps first word ("BBC"),
  # otherwise the initials of the first two words ("heise online" -> "HO").
  def feed_initials(feed)
    words = source_name(feed).split.reject { |word| word.casecmp?("the") }
    first_word = words.first.to_s
    return first_word if first_word.length.between?(2, 4) && first_word == first_word.upcase

    words.first(2).map { |word| word[0] }.join.upcase
  end

  # Picture shown inside a story-bar circle: that of the newest story in the
  # bubble that has one (`stories` is newest-first), or nil when none does.
  def story_circle_image_url(stories, image_urls)
    stories.lazy.filter_map { |story| image_urls[story.article.id].presence }.first
  end

  # Story-viewer key (and localStorage "seen" key) of the posted-news bubble.
  # Feed bubbles use their bare feed id, so the two never collide.
  POSTED_STORY_KEY = "posted".freeze
  # Telegram brand blue, for the posted-news bubble and its viewer avatar.
  POSTED_STORY_COLOR = "#229ed9".freeze

  # JSON for the story viewer, in the same order the bubbles are rendered
  # (each bubble's data-story-open indexes into this array): the single
  # "posted on Telegram" story first (when any news was posted), then one
  # entry per feed profile, each with its last-24-hours stories as pages
  # (title, short text, image, link).
  def story_viewer_json(profiles, image_urls, posted_stories: [])
    entries = []
    if posted_stories.any?
      entries << {
        key: POSTED_STORY_KEY,
        name: news_ui(:posted_stories),
        publisher: news_ui(:site_name),
        icon: "bi-telegram",
        initials: "",
        color: POSTED_STORY_COLOR,
        feed_url: home_path,
        latest: posted_stories.first.article_id,
        pages: posted_stories.map { |story| story_viewer_page(story, image_urls) }
      }
    end
    profiles.each do |profile|
      feed = profile.feed
      entries << {
        id: feed.id,
        key: feed.id.to_s,
        name: feed_display_name(feed),
        publisher: source_name(feed),
        initials: feed_initials(feed),
        color: category_color(feed.category),
        feed_url: channel_path(feed_id: feed.id),
        latest: profile.stories.first.article_id,
        pages: profile.stories.map { |story| story_viewer_page(story, image_urls) }
      }
    end
    entries.to_json
  end

  def story_viewer_page(story, image_urls)
    {
      title: story_title(story),
      text: story_page_text(story),
      image: image_urls[story.article.id],
      url: news_story_path(story),
      category: category_name(story.article.feed&.category),
      time: story_timestamp(story_time(story))
    }
  end

  # Plain-text teaser for a story page: markdown marks stripped, cut at a word.
  def story_page_text(story, length: 260)
    plain = strip_tags(story_body(story)).gsub(/[#*_>`]+/, "").squish
    truncate(plain, length: length, separator: " ")
  end

  # Friendly public URL for a story. Admin routes keep the plain numeric id.
  def news_story_path(translation) = news_path(id: translation.seo_param)
  def news_story_url(translation)  = news_url(id: translation.seo_param)

  # ASCII-only alias of a story (built from the English article slug). Persian
  # slugs are percent-encoded when shared, which chat apps truncate and X's card
  # crawler often rejects; this URL serves the same page. nil when the article
  # has no slug yet (pre-migration) or the story already has a Latin URL.
  def news_story_latin_url(translation)
    return nil if translation.is_a?(ArticleStory)
    slug = translation.article.try(:slug)
    slug.present? ? news_url(id: "a-#{slug}") : nil
  end

  # Address to share for a story in the current language (see ShortLink). A
  # story not translated yet only has an English one.
  def story_short_url(story)
    language = story.is_a?(ArticleStory) ? "en" : news_lang
    ShortLink.url(story.article_id, language) || short_link_url(code: ShortLink.code(story.article_id, language), lang: nil)
  end

  # Plain-markdown twin of a story page (LLM / reader-tool friendly).
  def news_story_markdown_url(translation) = news_url(id: translation.seo_param, format: :md)

  # Social share targets for a story. `native: true` entries use the intent
  # URL schemes of each network; the page script adds Web Share / copy-link.
  def share_links(url, title)
    encoded_url   = ERB::Util.url_encode(url)
    encoded_title = ERB::Util.url_encode(title)
    [
      { name: "Telegram", icon: "bi-telegram",  href: "https://t.me/share/url?url=#{encoded_url}&text=#{encoded_title}" },
      { name: "WhatsApp", icon: "bi-whatsapp",  href: "https://wa.me/?text=#{encoded_title}%20#{encoded_url}" },
      { name: "X",        icon: "bi-twitter-x", href: "https://twitter.com/intent/tweet?url=#{encoded_url}&text=#{encoded_title}" },
      { name: "Facebook", icon: "bi-facebook",  href: "https://www.facebook.com/sharer/sharer.php?u=#{encoded_url}" },
      { name: "LinkedIn", icon: "bi-linkedin",  href: "https://www.linkedin.com/sharing/share-offsite/?url=#{encoded_url}" }
    ]
  end

  # Fragment-cache key for the sidebar block: a sum of each story's updated_at
  # epoch (cheap, changes whenever any sidebar story changes) plus the total
  # story count so added/removed stories also bust the fragment.
  def news_sidebar_cache_key(sidebar_stories, all_stories_count, lang)
    version_sum = sidebar_stories.sum do |story|
      (story.respond_to?(:updated_at) ? story.updated_at : story.article.updated_at).to_i
    end
    [ "news/sidebar", version_sum, all_stories_count, lang ]
  end

  # Fragment-cache key for a tag page's story list. The digest covers every
  # listed story's version, its article's version (tagging an article touches
  # it), its image URL and the versions of the tags shown under it, so the
  # fragment busts when a story is added, removed, edited, re-imaged,
  # (un)tagged, or one of its tags is renamed. The tag's own version covers
  # renames of the page's tag.
  def news_tag_list_cache_key(tag, stories, image_urls, lang, tags_by_article = {})
    story_versions = stories.map do |story|
      item_tag_versions = Array(tags_by_article[story.article.id]).map(&:cache_key_with_version)
      [ story.cache_key_with_version, story.article.cache_key_with_version, image_urls[story.article.id], *item_tag_versions ].join("|")
    end
    [ "news/tag-list", tag, lang, stories.size, Digest::SHA256.hexdigest(story_versions.join("\n")) ]
  end

  # Publication time of a story — always the original article's date.
  # Falls back to article.created_at (ingest time) rather than the translation's
  # created_at so the displayed date is never the pipeline timestamp.
  def story_time(story) = story.article.published_at || story.article.created_at

  # Convert a Gregorian date to [jy, jm, jd] in the Jalali (Shamsi) calendar.
  # Uses the reference arithmetic algorithm (valid for 1976–2075 CE, sufficient for news).
  def gregorian_to_jalali(gy, gm, gd)
    g_y = gy - 1600
    g_m = gm - 1
    g_d = gd - 1

    g_d_no = (365 * g_y) + ((g_y + 3) / 4) - ((g_y + 99) / 100) + ((g_y + 399) / 400)
    [ 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 ].each_with_index do |days, i|
      break if i >= g_m
      g_d_no += days
    end
    g_d_no += 1 if g_m > 1 && ((g_y % 4 == 0 && g_y % 100 != 0) || g_y % 400 == 0)
    g_d_no += g_d

    j_d_no  = g_d_no - 79
    j_np    = j_d_no / 12053
    j_d_no %= 12053

    jy      = 979 + 33 * j_np + 4 * (j_d_no / 1461)
    j_d_no %= 1461

    if j_d_no >= 366
      jy     += (j_d_no - 1) / 365
      j_d_no  = (j_d_no - 1) % 365
    end

    jm = 0
    [ 31, 31, 31, 31, 31, 31, 30, 30, 30, 30, 30, 29 ].each_with_index do |days, i|
      break if j_d_no < days
      j_d_no -= days
      jm = i + 1
    end

    [ jy, jm + 1, j_d_no + 1 ]
  end

  # Render an integer using Eastern Arabic (Farsi) digits.
  def to_persian_digits(number)
    number.to_s.tr("0123456789", "۰۱۲۳۴۵۶۷۸۹")
  end

  # Format a Date/Time as a full Jalali date string with Persian digits.
  # e.g. "۲۸ خرداد ۱۴۰۵"
  def jalali_date_string(date_or_time)
    date    = date_or_time.respond_to?(:to_date) ? date_or_time.to_date : date_or_time
    jy, jm, jd = gregorian_to_jalali(date.year, date.month, date.day)
    "#{to_persian_digits(jd)} #{JALALI_MONTH_NAMES_FA[jm - 1]} #{to_persian_digits(jy)}"
  end

  # Short "x ago" style timestamp for a story (Persian or English per edition).
  # Persian edition always shows calendar dates in Jalali with Persian digits.
  def story_timestamp(time)
    return "" unless time

    seconds = (Time.current - time).to_i
    minutes = seconds / 60
    hours   = minutes / 60
    days    = hours / 24

    if english_edition?
      if minutes < 1     then "just now"
      elsif minutes < 60 then "#{minutes} min ago"
      elsif hours < 24   then "#{hours} hr ago"
      elsif days < 7     then "#{days} day#{'s' if days != 1} ago"
      else time.strftime("%d %b %Y")
      end
    else
      if minutes < 1     then "لحظاتی پیش"
      elsif minutes < 60 then "#{to_persian_digits(minutes)} دقیقه پیش"
      elsif hours < 24   then "#{to_persian_digits(hours)} ساعت پیش"
      elsif days < 7     then "#{to_persian_digits(days)} روز پیش"
      else jalali_date_string(time)
      end
    end
  end
end
