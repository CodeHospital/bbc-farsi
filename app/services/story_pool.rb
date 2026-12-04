# The newest published translation of every article, newest story first. Every
# public page needs this list, so each web process keeps one copy in memory
# instead of loading (and unmarshalling) thousands of records per request.
#
# The copy is checked for changes at most once per CHECK_INTERVAL. While one
# thread rebuilds it, other requests keep using the previous copy.
#
# Callers share the records: treat them as read-only.
module StoryPool
  CHECK_INTERVAL = 30.seconds

  Snapshot = Data.define(:stories, :version, :checked_at)

  @refresh_lock = Mutex.new
  @snapshot = nil
  # Off outside production so tests and development always see fresh data.
  @enabled = Rails.env.production?

  class << self
    attr_accessor :enabled

    def stories
      return load_stories unless enabled

      current = @snapshot
      return current.stories if fresh?(current)
      return refresh if current.nil?

      # Someone else is already rebuilding: serve the previous copy.
      return current.stories unless @refresh_lock.try_lock

      begin
        refresh_locked
      ensure
        @refresh_lock.unlock
      end
    end

    def reset! = @snapshot = nil

    def published_translations
      Translation.completed
        .where.not(translated_title: [ nil, "" ])
        .where(archived: false)
    end

    private

    def fresh?(snapshot)
      snapshot && monotonic_now - snapshot.checked_at < CHECK_INTERVAL
    end

    def refresh = @refresh_lock.synchronize { refresh_locked }

    def refresh_locked
      current = @snapshot
      return current.stories if fresh?(current)

      version = current_version
      stories = current && current.version == version ? current.stories : load_stories
      @snapshot = Snapshot.new(stories: stories, version: version, checked_at: monotonic_now)
      stories
    end

    # Moves whenever a translation or article is added, edited or archived.
    # Cheap aggregates — no rows are loaded.
    def current_version
      published = Translation.completed.where(archived: false)
      [ published.maximum(:updated_at), published.count, Article.maximum(:updated_at) ]
    end

    # Picks the newest version per article before loading any article text.
    def load_stories
      newest_ids = published_translations.joins(:article).merge(Article.not_archived)
        .order(created_at: :desc)
        .pluck(:article_id, :id)
        .uniq(&:first)
        .map(&:last)

      newest_ids.each_slice(1000)
        .flat_map { |ids| Translation.where(id: ids).includes(article: { feed: :publisher }).to_a }
        .sort_by { |translation| translation.article.published_at || translation.created_at }
        .reverse
        .freeze
    end

    def monotonic_now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
