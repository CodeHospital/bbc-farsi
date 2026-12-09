require "test_helper"

class LlmModelTest < ActiveSupport::TestCase
  setup { stub_llmarkt_config }
  teardown { restore_llmarkt_config }

  def stub_grid_models(grid_models)
    stub_request(:get, "#{Llmarkt.api_url}/models")
      .with(headers: { "Authorization" => "Bearer #{Llmarkt.api_key}" })
      .to_return(status: 200, body: grid_models.to_json, headers: { "Content-Type" => "application/json" })
  end

  test "refresh saves the listed models and marks unlisted saved ones as not offered" do
    LlmModel.create!(name: "retired:7b", worker_count: 4)
    stub_grid_models([
      { name: "qwen3:14b", display_name: "Qwen3 14B", family: "qwen3", worker_count: 3, supports_vision: false },
      { name: "gemma3:27b", display_name: "", worker_count: 1, supports_vision: true },
      { name: "" }
    ])

    assert_equal({ offered_count: 2, withdrawn_count: 1 }, LlmModel.refresh_from_llmondemand!)

    qwen_model = LlmModel.find_by!(name: "qwen3:14b")
    assert_equal [ "Qwen3 14B", "qwen3", 3, true ], [ qwen_model.display_name, qwen_model.family, qwen_model.worker_count, qwen_model.offered ]
    gemma_model = LlmModel.find_by!(name: "gemma3:27b")
    assert_equal [ "gemma3:27b", true ], [ gemma_model.display_name, gemma_model.supports_vision ]
    retired_model = LlmModel.find_by!(name: "retired:7b")
    assert_not retired_model.offered
    assert_equal 0, retired_model.worker_count
    assert_equal %w[gemma3:27b qwen3:14b], LlmModel.offered.alphabetical.pluck(:name)
    assert_not_nil LlmModel.last_refreshed_at
  end

  test "an empty answer keeps the saved models, marked not offered" do
    LlmModel.create!(name: "qwen3:14b", worker_count: 2)
    stub_grid_models([])

    assert_equal({ offered_count: 0, withdrawn_count: 1 }, LlmModel.refresh_from_llmondemand!)
    assert_equal 1, LlmModel.count
    assert_empty LlmModel.offered
  end

  test "refresh fails clearly when llmondemand errors or isn't configured" do
    stub_request(:get, "#{Llmarkt.api_url}/models").to_return(status: 401, body: '{"error":"unauthorized"}')
    error = assert_raises(LlmModel::RefreshFailed) { LlmModel.refresh_from_llmondemand! }
    assert_match "401", error.message

    with_llmarkt_disabled do
      assert_raises(LlmModel::RefreshFailed) { LlmModel.refresh_from_llmondemand! }
    end
  end

  test "picker_label shows the display name, the worker count, or that it isn't offered" do
    assert_equal "Qwen3 14B — qwen3:14b · 3 workers", LlmModel.new(name: "qwen3:14b", display_name: "Qwen3 14B", worker_count: 3).picker_label
    assert_equal "gemma3:27b · 1 worker", LlmModel.new(name: "gemma3:27b", display_name: "gemma3:27b", worker_count: 1).picker_label
    assert_equal "old:7b (not offered at the last refresh)", LlmModel.new(name: "old:7b", offered: false).picker_label
  end
end
