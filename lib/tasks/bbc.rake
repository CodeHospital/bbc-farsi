# Periodic work that used to run on the Solid Queue cron schedule. The
# worker role's BackgroundPollers run most of it; these tasks run it by hand
# or from an external scheduler (e.g. system cron).
#
#   bin/rails bbc:fetch             # pull every enabled RSS feed now
#   bin/rails bbc:fetch_scheduled   # pull only feeds scheduled for this hour
#   bin/rails bbc:autopost          # post active translations to autopost channels
#   bin/rails bbc:reclaim_stale     # resubmit LLM tasks whose llmondemand job went stale
#   bin/rails bbc:resubmit_pending  # submit LLM tasks still waiting to reach llmondemand
#
# Example crontab:
#   0    * * * *  cd /path/to/app && bin/rails bbc:fetch_scheduled >> log/cron.log 2>&1
#   */5  * * * *  cd /path/to/app && bin/rails bbc:autopost        >> log/cron.log 2>&1
#   */10 * * * *  cd /path/to/app && bin/rails bbc:reclaim_stale   >> log/cron.log 2>&1
namespace :bbc do
  desc "Fetch enabled RSS feeds and enqueue a rewrite task per new article"
  task fetch: :environment do
    count = FeedIngestor.run
    puts "Ingested #{count} new article(s)."
  end

  desc "Fetch only the enabled feeds scheduled for the current hour (run hourly from cron)"
  task fetch_scheduled: :environment do
    result = FeedIngestor.run_scheduled
    puts "Fetched #{result[:feed_count]} scheduled feed(s), ingested #{result[:new_count]} new article(s)."
  end

  desc "Make the latest due story zips now and send them to the admin bot"
  task story_animation: :environment do
    run = StoryAnimationRun.plan!(StoryAnimationSetting.current.last_due_at)
    StoryAnimationMaker.make_pending
    puts "#{run.day}: #{run.story_animations.reload.group_by(&:status).transform_values(&:size)}"
  end

  desc "Store lead images (og:image, else feed image) for articles not resolved yet. RETRY_MISSING=1 first re-queues articles still without an image"
  task resolve_images: :environment do
    if ENV["RETRY_MISSING"] == "1"
      puts "Re-queued #{ArticleImageResolver.reset_missing!} article(s) without an image."
    end

    total_resolved = 0
    loop do
      resolved_in_batch = ArticleImageResolver.resolve_pending
      break if resolved_in_batch.zero?

      total_resolved += resolved_in_batch
      puts "Resolved #{total_resolved} so far…"
    end
    puts "Resolved images for #{total_resolved} article(s)."
  end

  desc "Post active, completed translations to autopost channels"
  task autopost: :environment do
    count = Autoposter.run_all
    puts "Posted #{count} translation(s)."
  end

  desc "Resubmit claimed tasks whose llmondemand job has been silent longer than Task::STALE_AFTER"
  task reclaim_stale: :environment do
    count = Task.reclaim_stale!
    puts "Resubmitted #{count} stale task(s)."
  end

  desc "Submit every pending task to llmondemand (ones whose submission failed earlier)"
  task resubmit_pending: :environment do
    abort "llmondemand (llmarkt) is not configured — see bin/rails bbc:credentials." unless Llmarkt.enabled?

    count = Task.resubmit_pending!(older_than: 0.seconds)
    puts "Submitted #{count} pending task(s)."
  end

  desc "Enqueue an AI task to pick the homepage featured stories"
  task feature: :environment do
    candidates = FeaturedSelector.candidates
    if candidates.empty?
      puts "No translated stories to feature."
      next
    end

    abort Prompt.missing_model_message(:feature) unless Prompt.model_for(:feature)

    task = Task.enqueue_feature(candidates)
    puts "Enqueued feature task (#{task.model}) over #{candidates.size} candidate(s)."
  end

  desc "Backfill slug columns for existing translations and articles (run once after the slug migration)"
  task backfill_slugs: :environment do
    unless Translation.column_names.include?("slug")
      abort "slug column not found — run bin/rails db:migrate first."
    end
    translation_count = 0
    Translation.where(slug: nil).find_each do |translation|
      translation.save!
      translation_count += 1
      print "."
    end
    article_count = 0
    Article.where(slug: nil).find_each do |article|
      article.save!
      article_count += 1
      print "."
    end
    puts "\nBackfilled #{translation_count} translation(s) and #{article_count} article(s)."
  end

  desc "List which app credentials are set or missing (names only — values are never printed)"
  task credentials: :environment do
    required = %i[admin_username admin_password admin_email]
    required << :database_url if Rails.env.production?
    optional = %i[app_base_url llmarkt_api_url llmarkt_api_key llmarkt_model_match resend_api_key sender_email
                  sentry_dsn telegram_admin_bot_token telegram_admin_chat_id telegram_admin_webhook_secret
                  contact_email ip_location_api_url legacy_api_on_public rails_log_level rails_max_threads]

    missing_required = required.reject { |key| AppCredentials.fetch(key).present? }
    { "required" => required, "optional" => optional }.each do |group, keys|
      keys.each { |key| puts format("  %-8s %-30s %s", group, key, AppCredentials.fetch(key).present? ? "set" : "MISSING") }
    end
    abort "Missing required credentials: #{missing_required.join(', ')} — run bin/rails credentials:edit" if missing_required.any?
  end

  desc "Enqueue AI bias/fact analysis tasks for non-archived articles that have no analysis yet (backfill)"
  task analyze: :environment do
    candidates = ArticleAnalyzer.unanalyzed_candidates
    if candidates.none?
      puts "No unanalyzed articles."
      next
    end

    analyze_model = Prompt.model_for(:analyze)
    abort Prompt.missing_model_message(:analyze) unless analyze_model

    enqueued_count = 0
    candidates.find_each do |article|
      Task.enqueue_analyze(article)
      enqueued_count += 1
    end
    puts "Enqueued #{enqueued_count} analyze task(s) (#{analyze_model})."
  end

  desc "Enqueue a fresh AI bias/fact analysis for every non-archived article (low priority, skips already-queued ones)"
  task reanalyze: :environment do
    analyze_model = Prompt.model_for(:analyze)
    abort Prompt.missing_model_message(:analyze) unless analyze_model

    enqueued_count = 0
    ArticleAnalyzer.reanalysis_candidates.find_each do |article|
      Task.enqueue_analyze(article, priority: ArticleAnalyzer::REANALYSIS_PRIORITY)
      enqueued_count += 1
    end
    puts "Enqueued #{enqueued_count} reanalyze task(s) (#{analyze_model}, priority #{ArticleAnalyzer::REANALYSIS_PRIORITY})."
  end

  desc "Enqueue AI tag-generation tasks for translated articles that have no tags yet"
  task tag: :environment do
    candidates = TagGenerator.untagged_candidates
    if candidates.empty?
      puts "No untagged translated articles."
      next
    end

    tag_model = Prompt.model_for(:tag)
    abort Prompt.missing_model_message(:tag) unless tag_model

    candidates.each { |translation| Task.enqueue_tag(translation) }
    puts "Enqueued #{candidates.size} tag task(s) (#{tag_model})."
  end

  desc "One-off: give articles created before feed tags existed their feed's tag"
  task backfill_feed_tags: :environment do
    puts "Attached feed tags to #{TagGenerator.backfill_feed_tags!} article(s)."
  end

  desc "One-off: move AI tags cached before tags were stored in the database into the tags tables"
  task import_cached_tags: :environment do
    puts "Imported cached tags for #{TagGenerator.import_cached_tags!} article(s)."
  end
end
