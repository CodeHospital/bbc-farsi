Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # Each section below only matches on its own host and in a process whose
  # APP_ROLE serves it (see AppHosts / AppRole). Without admin_base_url in
  # credentials there is no split: every section answers on any host and the
  # admin UI stays under /admin. With it set, the admin UI lives at the root of
  # the admin host — helper names (admin_articles_path, …) don't change.
  admin_path_prefix  = AppHosts.split? ? "/" : "admin"
  api_landing_path   = AppHosts.api_landing_at_root? ? "/" : "/api"
  worker_path_prefix = AppHosts.split? && AppHosts.worker_host.present? ? "/" : "worker"

  # ── Admin (admin.khabarestan.com) ───────────────────────────────────────────
  constraints(AppHosts.constraint_for(:admin)) do
    # Only admin pages subscribe to live updates.
    mount ActionCable.server => "/cable"

    namespace :admin, path: admin_path_prefix do
      root "dashboard#index"

      get  "login",  to: "sessions#new",     as: :login
      post "login",  to: "sessions#create"
      delete "logout", to: "sessions#destroy", as: :logout

      resources :password_resets, only: %i[new create edit update], param: :token

      resources :feeds, only: %i[index new create edit update destroy] do
        member     { patch :toggle; post :fetch; patch :schedule; patch :autopost_channel }
        collection { post :seed }
      end

      resources :publishers, only: %i[index new create edit update destroy]

      resources :edit_links, only: :destroy

      resources :articles, only: %i[index show] do
        resources :edit_links, only: :create
        # An article's tags: add (existing or new tag) / remove.
        resources :tags, only: %i[create destroy], controller: "article_tags"
        member do
          post :rewrite
          post :multi_rewrite
          post :translate
          post :translate_original
          post :multi_translate
          post :archive
          post :unarchive
          post :bump_priority
          post :analyze
          patch :update_analysis
        end
        collection do
          post :bulk_rewrite
          post :bulk_translate
          post :bulk_analyze
          post :analyze_missing
          post :reanalyze_all
        end
      end

      resources :rewrites, only: %i[index show edit update] do
        member do
          post :rerun
          post :activate
          post :archive
        end
        collection do
          post :bulk_rerun
        end
      end

      resources :prompts, only: %i[index show edit update] do
        member { post :revert }
      end

      resources :translations, only: %i[index show edit update] do
        member do
          post :rerun
          post :activate
          post :refine
          post :post_to_channel
          post :post_to_all_channels
          post :archive
          post :unarchive
          post :toggle_manual_edit
        end
        collection do
          post :bulk_rerun
          post :bulk_refine
        end
      end

      # Edits by editors flagged `requires_edit_approval`, awaiting review.
      resources :pending_edits, only: %i[index show destroy] do
        member do
          post :approve
          post :reject
        end
      end

      # Anonymous reader reports awaiting review.
      resources :article_reports, only: %i[index update]

      # Daily story zips.
      resources :story_animations, only: %i[index update] do
        member do
          get  :download
          get  :poster
          post :retry
        end
        collection { patch :settings }
      end

      # Bilingual article tags (admins and unrestricted editors).
      resources :tags, only: %i[index create update destroy]

      # Phrases that make feed ingestion skip an entry (admin-only).
      resources :skip_phrases, only: %i[index create update destroy] do
        member { patch :toggle }
      end

      resources :telegram_channels, only: %i[index new create edit update destroy] do
        member { patch :toggle }
      end

      resources :telegram_posts, only: %i[index show] do
        member do
          patch :cancel
          patch :retry
        end
      end

      resources :ollama_servers, only: %i[index new create edit update destroy] do
        member { patch :toggle }
      end

      resources :tasks, only: %i[index show] do
        member do
          post  :retry
          post  :cancel
          patch :prioritize
        end
        collection do
          patch :bulk_prioritize
        end
      end

      # Maintenance actions (queue cleanup, etc.).
      resource :housekeeping, only: :show, controller: :housekeeping do
        post :abort_pending_tasks
      end

      # Page-view analytics dashboard.
      resource :analytics, only: :show, controller: :analytics

      # Cached IP → country geolocation lookups.
      resources :ip_geolocations, only: %i[index destroy]

      # Admin/editor accounts (admin-only).
      resources :users, only: %i[index new create edit update] do
        member { patch :toggle }
      end

      # System-wide "who did what" audit log (admin-only).
      resources :activity_logs, only: :index
    end
  end

  # ── API (api.khabarestan.com) ───────────────────────────────────────────────
  constraints(AppHosts.constraint_for(:api)) do
    # Public landing page with stats on the tasks processed through the API
    # (ApiLandingController). "/" on the API host, /api otherwise.
    constraints(AppHosts.api_landing_constraint) do
      get api_landing_path, to: "api_landing#show", as: :api_landing
    end

    # Worker-facing task queue API (bearer-token protected).
    namespace :api do
      get  "tasks/next",         to: "tasks#claim"
      post "tasks/:id/complete", to: "tasks#complete"
      post "tasks/:id/fail",     to: "tasks#mark_failed"

      # Public webhook llmarkt (vibeearning) POSTs job results to. Auth is the
      # signed token in the query string, not the worker bearer token.
      post "llm_callbacks",      to: "llm_callbacks#create"

      # Public webhook Telegram POSTs admin-bot button taps to. Auth is the
      # X-Telegram-Bot-Api-Secret-Token header, not the worker bearer token.
      post "telegram_admin/webhook", to: "telegram_admin#webhook"
    end
  end

  # ── Worker status (worker.khabarestan.com) ──────────────────────────────────
  # Poller + task-queue health; anyone sees the summary, signed-in users the
  # details (WorkerStatusController). /worker on the public host when there is
  # no worker_base_url.
  constraints(AppHosts.constraint_for(:worker)) do
    scope worker_path_prefix, as: :worker do
      root to: "worker_status#show"
      get "status", to: "worker_status#show", as: :status

      get    "login",  to: "worker_sessions#new",     as: :login
      post   "login",  to: "worker_sessions#create"
      delete "logout", to: "worker_sessions#destroy", as: :logout
    end
  end

  # ── Short links (l.khabarestan.com) ─────────────────────────────────────────
  # Only on the short host; the public portal has /l/:code.
  constraints(AppHosts.constraint_for(:short)) do
    get ":code", to: "news#short_link", as: :short_host_link, constraints: { code: ShortLink::CODE_PATTERN }, format: false
    root to: redirect(status: 302) { |_path_params, _request| "#{AppHosts.public_base_url}/" }, as: :short_host_root
  end

  # ── Public portal (www.khabarestan.com) ─────────────────────────────────────
  constraints(AppHosts.constraint_for(:public)) do
    # khabarestan.com ↔ www.khabarestan.com: the twin of app_base_url's host
    # 301-redirects to the canonical public URL, keeping the path and query.
    if AppHosts.split?
      constraints(->(request) { AppHosts.public_host_alias_request?(request) }) do
        match "(*any_path)", via: %i[get head], format: false,
              to: redirect(status: 301) { |_path_params, request| AppHosts.canonical_public_url(request) }
      end
    end

    # Old /admin bookmarks and links keep working after the split.
    if AppHosts.split?
      get "admin(/*admin_path)", format: false,
          to: redirect(status: 301) { |path_params, request| AppHosts.admin_redirect_url(path_params[:admin_path], request.query_string) }
    end

    # An article's lead image served from our own host — TikTok only pulls
    # images from verified domains (see ArticleImagesController / TiktokPoster).
    get "media/articles/:id/image", to: "article_images#show", as: :article_image, format: false

    # Short story links (ShortLink); also on the short host.
    get "l/:code", to: "news#short_link", as: :short_link, constraints: { code: ShortLink::CODE_PATTERN }, format: false

    # Daily story zips (StoryAnimationsController).
    get  "media/story-zips/:id/:key.zip", to: "story_animations#download", as: :story_zip,        format: false
    get  "media/story-zips/:id/:key.jpg", to: "story_animations#poster",   as: :story_zip_poster, format: false
    post "media/story-zips/:id/view",     to: "story_animations#view",     as: :story_zip_view,   format: false

    # Public "magic link" for proposing an edit to one article without an
    # account (see EditLink / GuestEditsController).
    get  "edit/:token",        to: "guest_edits#show",   as: :guest_edit
    post "edit/:token",        to: "guest_edits#create"
    get  "edit/:token/thanks", to: "guest_edits#thanks", as: :guest_edit_thanks

    # Anonymous reader reports. POST only (see ReportGuard).
    post "report/:article_id", to: "article_reports#create", as: :article_report, constraints: { article_id: /\d+/ }

    # Public-facing site (no auth): latest translated/refined news, magazine style.
    # The (:lang) optional segment makes `lang: "en"` a URL path prefix (/en/…)
    # rather than a query param, so default_url_options propagates it cleanly.
    scope "(:lang)", constraints: { lang: /en/ } do
      resources :news, only: %i[index show]
      get "search",             to: "news#search", as: :news_search
      get "feed",               to: "news#feed",   as: :news_feed, defaults: { format: "xml" }
      get "category/:category", to: "news#index",  as: :category
      get "channel/:feed_id",   to: "news#index",  as: :channel
      get "tag/:id",            to: "news#tag",    as: :news_tag
      get "tags",               to: "news#tags",   as: :news_tags
      get "terms",              to: "news#terms",   as: :terms
      get "privacy",            to: "news#privacy", as: :privacy
    end
    get "/en", to: "news#index", defaults: { lang: "en" }, as: :en_root
    get "sitemap.xml", to: "news#sitemap", defaults: { format: "xml" },  as: :sitemap
    get "robots.txt",  to: "news#robots",  defaults: { format: "text" }, as: :robots
    get "llms.txt",    to: "news#llms",    defaults: { format: "text" }, as: :llms

    root to: "news#index"
  end
end
