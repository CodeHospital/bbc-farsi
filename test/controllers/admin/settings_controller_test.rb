require "test_helper"

class Admin::SettingsControllerTest < ActionDispatch::IntegrationTest
  test "editors can't open settings or refresh models" do
    log_in_as(create_editor_user)

    get admin_settings_path
    assert_redirected_to admin_root_path
    post refresh_llm_models_admin_settings_path
    assert_redirected_to admin_root_path
  end

  test "settings lists the saved models, which prompts use them, and when they were refreshed" do
    LlmModel.create!(name: "qwen3:14b", display_name: "Qwen3 14B", worker_count: 3, last_offered_at: 1.hour.ago)
    LlmModel.create!(name: "retired:7b", offered: false)
    log_in_as

    get admin_settings_path
    assert_response :success
    assert_select "td code", text: "qwen3:14b"
    assert_select ".badge", text: "not offered"
    assert_select "a[href=?]", edit_admin_prompt_path(Prompt.find_by!(key: "rewrite_body")), text: "rewrite_body"
    assert_match "about 1 hour ago", response.body
  end

  test "refresh fetches llmondemand's models once and saves them" do
    log_in_as
    stub_llmarkt_config
    stub_request(:get, "#{Llmarkt.api_url}/models")
      .to_return(status: 200, body: [ { name: "qwen3:14b", worker_count: 2 } ].to_json, headers: { "Content-Type" => "application/json" })

    post refresh_llm_models_admin_settings_path

    assert_redirected_to admin_settings_path
    assert_equal "llmondemand offers 1 model(s).", flash[:notice]
    assert_equal [ "qwen3:14b" ], LlmModel.offered.pluck(:name)
    assert_requested :get, "#{Llmarkt.api_url}/models", times: 1
  ensure
    restore_llmarkt_config
  end

  test "a failed refresh shows why and keeps the saved list" do
    LlmModel.create!(name: "qwen3:14b")
    log_in_as

    post refresh_llm_models_admin_settings_path

    assert_match "Couldn't refresh the models", flash[:alert]
    assert_equal [ "qwen3:14b" ], LlmModel.offered.pluck(:name)
  end
end
