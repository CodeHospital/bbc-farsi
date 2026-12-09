require "test_helper"

class AppCredentialsTest < ActiveSupport::TestCase
  test "fetch treats blank strings as unset" do
    stub_credentials(llmarkt_api_key: "  ", app_base_url: "https://app.test")

    assert_nil AppCredentials.fetch(:llmarkt_api_key)
    assert_equal "https://app.test", AppCredentials.fetch(:app_base_url)
  end
end
