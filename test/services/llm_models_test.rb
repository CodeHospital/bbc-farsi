require "test_helper"

class LlmModelsTest < ActiveSupport::TestCase
  setup do
    stub_llmarkt_config
    Rails.cache.delete(LlmModels::CACHE_KEY)
  end

  teardown { restore_llmarkt_config }

  test "available normalizes and sorts the grid's models" do
    stub_request(:get, "#{Llmarkt.api_url}/models").to_return(
      status: 200, headers: { "Content-Type" => "application/json" },
      body: [ { name: "qwen3:14b", display_name: "Qwen3 14B", worker_count: 3, supports_vision: false },
              { name: "gemma3:27b", display_name: "", worker_count: 1, supports_vision: true },
              { name: "" } ].to_json
    )

    assert_equal [
      { name: "gemma3:27b", display_name: "gemma3:27b", worker_count: 1, supports_vision: true },
      { name: "qwen3:14b", display_name: "Qwen3 14B", worker_count: 3, supports_vision: false }
    ], LlmModels.fetch_models
  end

  test "an API failure gives an empty list" do
    stub_request(:get, "#{Llmarkt.api_url}/models").to_return(status: 500, body: "boom")

    assert_nil LlmModels.fetch_models
    assert_equal [], LlmModels.available
  end

  test "available is empty when llmarkt is not configured" do
    with_llmarkt_disabled { assert_equal [], LlmModels.available }
  end
end
