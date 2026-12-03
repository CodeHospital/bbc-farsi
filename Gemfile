source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.0.5"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Databases: SQLite in development/test, PostgreSQL in production (DATABASE_URL).
# See the `:development, :test` and `:production` groups below.
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Pin below 3.0: ActiveSupport::JSON.encode/decode still pass the `quirks_mode:`
# keyword to ::JSON.generate/parse, which json 3.x removed (ArgumentError:
# unknown keyword: quirks_mode).
gem "json", "< 3"

# BBC news fetching
gem "feedjira", "~> 4.0"
gem "httparty", "~> 0.24"

# Telegram bot
gem "telegram-bot-ruby", "~> 2.4"

# Env vars
gem "dotenv-rails", "~> 2.8"

# Error tracking — reports every rescued exception (not just ones that bubble
# up unhandled) to Sentry. Inert until SentryConfig.dsn is set (see
# config/initializers/sentry.rb).
gem "sentry-ruby"
gem "sentry-rails"

# Pagination
gem "pagy", "~> 43.5"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# Tracks who changed what and keeps a full version history of edited records
# (Rewrites, Translations, Feeds, Telegram channels, Ollama servers, Users).
gem "paper_trail"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Database-backed cache store (Rails.cache). Background work is handled by an
# external worker client over the task API, not an in-app job queue.
gem "solid_cache"

# Database-backed Action Cable adapter for production (H-11 from plan2.md):
# the previous `async` adapter only delivers broadcasts within the same
# process, so it silently misses anything broadcast from a rake task/console
# and breaks with more than one web process. Lives in the primary database,
# same pattern as solid_cache above.
gem "solid_cable", "~> 4.0"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# Draws story pictures (StoryPicture). Needs the libvips system library, so it
# is only loaded where pictures are drawn.
gem "ruby-vips", "~> 2.2", require: false

# PostgreSQL is the production database (connected via DATABASE_URL).
group :production do
  gem "pg", "~> 1.5"
end

group :development, :test do
  # SQLite for local development and the test suite.
  gem "sqlite3", ">= 2.1"

  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "minitest", "~> 5.0"
  gem "webmock", "~> 3.0"

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"
end

gem "json-repair", "~> 0.15.0"
