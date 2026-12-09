ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "minitest/mock"
require "webmock/minitest"

# Stub all real HTTP except localhost (Capybara, etc.)
WebMock.disable_net_connect!(allow_localhost: true)

# Never read the real llmarkt credentials/ENV in tests. With them set, every
# Task created in the suite would fire its after_create_commit auto-submit at the
# live grid. Default llmarkt OFF here; tests that exercise it opt in explicitly
# via `stub_llmarkt_config` (see ActiveSupport::TestCase below).
%i[api_url api_key app_base_url].each do |llmarkt_config_method|
  Llmarkt.define_singleton_method(llmarkt_config_method) { nil }
end

# Never read the real Telegram admin-bot credentials/ENV in tests. With them
# set, every translate/refine Task#complete! in the suite would try to DM the
# real bot. Default it OFF here; tests that exercise it opt in explicitly via
# `stub_telegram_admin_bot_config`.
%i[bot_token chat_id webhook_secret].each do |telegram_admin_bot_config_method|
  TelegramAdminBot.define_singleton_method(telegram_admin_bot_config_method) { nil }
end

# Never read the real admin/API hosts from credentials in tests. With them set,
# the app boots split across domains and every /admin/... request 404s on the
# test host. Default to one host (no split); tests that exercise the split opt
# in via `stub_split_hosts`. Routes are drawn at boot, so redraw them now.
%i[admin_base_url configured_api_base_url worker_base_url short_base_url].each do |split_host_method|
  AppHosts.define_singleton_method(split_host_method) { nil }
end
Rails.application.reload_routes!

# Never read the real IP-location endpoint from credentials in tests. Point the
# lookup at a fixed fake URL; tests stub it with WebMock (see
# GuestEditsControllerTest#stub_location_lookup).
IP_LOCATION_TEST_URL = "https://relay.test.invalid/api/v1/locations".freeze
AppCredentials.define_singleton_method(:ip_location_api_url) { IP_LOCATION_TEST_URL }

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)

    # Request-builder services (ArticleRewriter, ArticleTranslator, ...) read
    # their prompt text from the DB (see Prompt.current_version); every test
    # needs the default prompts present, same as production/dev get them via
    # db/seeds.rb. Idempotent, so safe to run before every test.
    setup { Prompt.seed_defaults! }

    # Every stage needs a prompt model to enqueue work (Prompt.model_for);
    # production gets them from the admin. Tests that need a stage without a
    # model clear it with assign_prompt_models!(rewrite: nil).
    DEFAULT_TEST_PROMPT_MODELS = {
      analyze: "qwen3:14b", rewrite: "qwen3:14b", translate: "aya-expanse:32b",
      refine: "qwen3:14b", tag: "qwen3:14b", feature: "qwen3:14b"
    }.freeze
    setup { assign_prompt_models!(DEFAULT_TEST_PROMPT_MODELS) }

    # Feed ingestion reads its skip phrases from the DB (see SkipPhrase).
    setup { SkipPhrase.seed_defaults! }

    # ── Fixture helpers ──────────────────────────────────────────────────────

    # Sets the model of every prompt of each given stage, e.g.
    # assign_prompt_models!(rewrite: "llama3:70b", analyze: nil).
    def assign_prompt_models!(models_by_stage)
      models_by_stage.each do |stage, model|
        Prompt.where(key: Prompt::STAGE_PROMPT_KEYS.fetch(stage.to_s)).update_all(llm_model: model)
      end
    end

    # What llmarkt submission does to the next pending task (highest priority
    # first): mark it claimed. Llmarkt is off in tests, so tasks stay pending.
    def claim_next_pending_task
      Task.pending.by_priority.first&.tap(&:mark_claimed!)
    end

    def build_feed(attrs = {})
      # unique URL per call so tests that create multiple feeds don't collide
      Feed.new({ name: "Technology", url: "https://feeds.bbci.co.uk/news/test-#{SecureRandom.hex(6)}.rss", category: "technology" }.merge(attrs))
    end

    def create_feed(attrs = {})
      build_feed(attrs).tap(&:save!)
    end

    def create_article(feed: nil, attrs: {})
      feed ||= create_feed
      Article.create!({
        feed:,
        title:       "Test article title",
        url:         "https://www.bbc.co.uk/news/test-#{SecureRandom.hex(4)}",
        description: "A short test description.",
        status:      "pending"
      }.merge(attrs))
    end

    def create_rewrite(article: nil, attrs: {})
      article ||= create_article
      Rewrite.create!({ article:, llm_model: "qwen3:14b", status: "completed", content: "Rewritten text." }.merge(attrs))
    end

    def create_translation(rewrite: nil, attrs: {})
      rewrite ||= create_rewrite
      Translation.create!({
        rewrite:,
        article:         rewrite.article,
        llm_model:       "aya-expanse:32b",
        prompt_name:     "prompt",
        translated_title: "عنوان",
        translated_body:  "متن ترجمه شده",
        status:          "completed"
      }.merge(attrs))
    end

    # ── Rails credentials ─────────────────────────────────────────────────────
    # Override the given credential keys (nil = unset) for the rest of the
    # test; any other key still reads the real credentials. Restored in
    # teardown. All app config is read via Rails.application.credentials.dig
    # (see AppCredentials), so this is the one seam tests need.
    def stub_credentials(**overridden_values)
      credentials  = Rails.application.credentials
      original_dig = credentials.method(:dig)
      credentials.define_singleton_method(:dig) do |key, *nested_keys|
        if nested_keys.empty? && overridden_values.key?(key)
          overridden_values[key]
        else
          original_dig.call(key, *nested_keys)
        end
      end
      @restore_stubbed_credentials = -> { credentials.singleton_class.send(:remove_method, :dig) }
    end

    teardown do
      restore_split_hosts
      @restore_stubbed_credentials&.call
      @restore_stubbed_credentials = nil
    end

    def create_channel(attrs = {})
      TelegramChannel.create!({ name: "Test Channel", token: "123:abc", channel_id: "@testchannel" }.merge(attrs))
    end

    # ── Telegram admin bot test helpers ────────────────────────────────────────
    # Override TelegramAdminBot's config deterministically so tests never depend
    # on (or reach) real credentials/ENV. Tests still stub Telegram::Bot::Client
    # for the actual HTTP (see TelegramPosterTest for the established pattern).

    TELEGRAM_ADMIN_BOT_TEST_CONFIG = {
      bot_token: "admin-bot-token", chat_id: "12345", webhook_secret: "test-webhook-secret"
    }.freeze

    def stub_telegram_admin_bot_config(**overrides)
      @telegram_admin_bot_config_originals ||= {}
      TELEGRAM_ADMIN_BOT_TEST_CONFIG.merge(overrides).each do |name, value|
        @telegram_admin_bot_config_originals[name] ||= TelegramAdminBot.method(name)
        TelegramAdminBot.define_singleton_method(name) { value }
      end
    end

    def restore_telegram_admin_bot_config
      @telegram_admin_bot_config_originals&.each { |name, meth| TelegramAdminBot.define_singleton_method(name, meth) }
      @telegram_admin_bot_config_originals = nil
    end

    ADMIN_CREDENTIALS = ActionController::HttpAuthentication::Basic.encode_credentials("testadmin", "testpass")

    # ── Auth helpers ─────────────────────────────────────────────────────────
    # Unique username per call (parallel workers + repeated calls in one test).

    TEST_USER_PASSWORD = "testpass123".freeze

    def create_admin_user(attrs = {})
      key = SecureRandom.hex(4)
      User.create!({ username: "admin-#{key}", email: "admin-#{key}@test.example", password: TEST_USER_PASSWORD, role: "admin" }.merge(attrs))
    end

    def create_editor_user(attrs = {})
      key = SecureRandom.hex(4)
      User.create!({ username: "editor-#{key}", email: "editor-#{key}@test.example", password: TEST_USER_PASSWORD, role: "editor" }.merge(attrs))
    end

    # Logs in as the given user (or a freshly created admin) via the real
    # login form/session, so controller tests exercise the same path a
    # browser would. Returns the user that was signed in.
    def log_in_as(user = nil)
      user ||= create_admin_user
      post admin_login_path, params: { username: user.username, password: TEST_USER_PASSWORD }
      user
    end

    # ── llmarkt test helpers ──────────────────────────────────────────────────
    # Override Llmarkt's config deterministically so tests never depend on (or
    # reach) the real grid configured in Rails credentials / ENV. Tests still
    # stub LlmarktClient or WebMock for the actual HTTP.

    LLMARKT_TEST_CONFIG = {
      api_url:      "https://llmarkt.test/api/v1",
      api_key:      "test-key",
      app_base_url: "https://app.test"
    }.freeze

    # Opts a test into the public/admin/API domain split (see AppHosts). Routes
    # are drawn from the hosts, so they are redrawn here and again on teardown.
    def stub_split_hosts(admin_base_url:, api_base_url: nil, worker_base_url: nil, short_base_url: nil)
      AppHosts.define_singleton_method(:admin_base_url) { admin_base_url }
      AppHosts.define_singleton_method(:configured_api_base_url) { api_base_url }
      AppHosts.define_singleton_method(:worker_base_url) { worker_base_url }
      AppHosts.define_singleton_method(:short_base_url) { short_base_url }
      Rails.application.reload_routes!
      @split_hosts_stubbed = true
    end

    def restore_split_hosts
      return unless @split_hosts_stubbed

      %i[admin_base_url configured_api_base_url worker_base_url short_base_url].each do |split_host_method|
        AppHosts.define_singleton_method(split_host_method) { nil }
      end
      Rails.application.reload_routes!
      @split_hosts_stubbed = false
    end

    def stub_llmarkt_config(**overrides)
      @llmarkt_config_originals ||= {}
      LLMARKT_TEST_CONFIG.merge(overrides).each do |name, value|
        @llmarkt_config_originals[name] ||= Llmarkt.method(name)
        Llmarkt.define_singleton_method(name) { value }
      end
      # Pages with a model picker ask llmondemand for its models; answer with
      # none unless the test stubs LlmModels or this request itself.
      stub_request(:get, "#{Llmarkt.api_url}/models")
        .to_return(status: 200, body: "[]", headers: { "Content-Type" => "application/json" })
    end

    def restore_llmarkt_config
      @llmarkt_config_originals&.each { |name, meth| Llmarkt.define_singleton_method(name, meth) }
      @llmarkt_config_originals = nil
    end

    # ── Article image helpers ─────────────────────────────────────────────────
    # Channel posters may resolve an unresolved article's og:image over HTTP
    # (ArticleImageFetcher.call(resolve: true)). Tests that post without caring
    # about the image call this so WebMock never sees that GET.
    def stub_article_image_lookup(image_url = nil)
      @article_image_lookup_original ||= ArticleImageFetcher.method(:call)
      ArticleImageFetcher.define_singleton_method(:call) { |_article, **| image_url }
    end

    def restore_article_image_lookup
      ArticleImageFetcher.define_singleton_method(:call, @article_image_lookup_original) if @article_image_lookup_original
      @article_image_lookup_original = nil
    end

    # Run a block with llmarkt forced off (e.g. to create a task without firing
    # the after_create_commit auto-submit), then restore the previous behaviour.
    def with_llmarkt_disabled
      original = Llmarkt.method(:enabled?)
      Llmarkt.define_singleton_method(:enabled?) { false }
      yield
    ensure
      Llmarkt.define_singleton_method(:enabled?, original)
    end
  end
end
