# Single place the app reads its configuration secrets from: Rails encrypted
# credentials (`bin/rails credentials:edit`). ENV is NOT consulted — every
# app-level setting lives in credentials (see config/credentials.example.yml
# for the full list of keys). Only process-level knobs that must exist before
# credentials can be read, or that differ per container, stay in the
# environment (RAILS_MASTER_KEY, RAILS_ENV, PORT, WEB_CONCURRENCY, PIDFILE,
# APP_ROLE — and Puma's thread count, config/puma.rb loads before Rails).
#
# Boot-time config (config/database.yml, config/environments/production.rb,
# config/initializers/*) runs before the autoloader and so reads
# Rails.application.credentials directly with the same keys.
module AppCredentials
  module_function

  # Blank values count as unset.
  def fetch(key)
    value = Rails.application.credentials.dig(key)
    value.is_a?(String) ? value.presence : value
  end

  # IP → location lookup endpoint (our relay service), e.g.
  # https://relay.codehospital.com/api/v1/locations — the client appends ?ip=.
  # Nil when unset, in which case page views are recorded without a location.
  def ip_location_api_url = fetch(:ip_location_api_url)
end
