require "test_helper"

class Admin::PromptsControllerTest < ActionDispatch::IntegrationTest
  setup { @prompt = Prompt.find_by!(key: "translate") }

  test "index lists all prompts" do
    log_in_as
    get admin_prompts_path
    assert_response :success
    assert_select "code", text: "translate"
  end

  test "show renders the current content and version history" do
    log_in_as
    get admin_prompt_path(@prompt)
    assert_response :success
    assert_match "expert English-to-Farsi news translator", response.body
  end

  test "update with changed content creates a new version and redirects" do
    admin = log_in_as
    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, description: @prompt.description, content: "Brand new tag instructions." } }

    assert_response :redirect
    @prompt.reload
    assert_equal 2, @prompt.current_prompt_version.number
    assert_equal "Brand new tag instructions.", @prompt.current_prompt_version.content
    assert_equal admin, @prompt.current_prompt_version.user
  end

  test "update with unchanged content does not create a noise version" do
    log_in_as
    original_version = @prompt.current_prompt_version

    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, description: @prompt.description, content: original_version.content } }

    assert_response :redirect
    assert_equal original_version, @prompt.reload.current_prompt_version
  end

  test "revert creates a new version copying an older one's content" do
    log_in_as
    v1 = @prompt.current_prompt_version
    @prompt.add_version!("A second draft.", user: create_admin_user)

    post revert_admin_prompt_path(@prompt, version_id: v1.id)

    assert_response :redirect
    assert_equal v1.content, @prompt.reload.current_prompt_version.content
    assert_equal 3, @prompt.prompt_versions.count
  end

  test "editors can edit prompts (not admin-only)" do
    log_in_as(create_editor_user)

    get edit_admin_prompt_path(@prompt)
    assert_response :success

    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, description: @prompt.description, content: "Editor-written instructions." } }
    assert_response :redirect
    assert_equal "Editor-written instructions.", @prompt.reload.current_prompt_version.content
  end

  test "admin can set and clear a prompt's model" do
    log_in_as
    get edit_admin_prompt_path(@prompt)
    assert_select "[name='prompt[llm_model]']"

    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, content: @prompt.current_prompt_version.content, llm_model: "  qwen3:14b  " } }
    assert_response :redirect
    assert_equal "qwen3:14b", @prompt.reload.llm_model

    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, content: @prompt.current_prompt_version.content, llm_model: "" } }
    assert_nil @prompt.reload.llm_model
  end

  test "editors cannot change a prompt's model" do
    @prompt.update!(llm_model: "qwen3:14b")
    log_in_as(create_editor_user)

    get edit_admin_prompt_path(@prompt)
    assert_select "[name='prompt[llm_model]']", count: 0

    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, content: @prompt.current_prompt_version.content, llm_model: "llama3:8b" } }
    assert_response :redirect
    assert_equal "qwen3:14b", @prompt.reload.llm_model
  end

  test "admin can turn a prompt's web tools off and on" do
    log_in_as
    assert @prompt.web_tools, "web tools default to on"
    get edit_admin_prompt_path(@prompt)
    assert_select "input[type=checkbox][name='prompt[web_tools]']"

    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, content: @prompt.current_prompt_version.content, web_tools: "0" } }
    assert_response :redirect
    assert_not @prompt.reload.web_tools

    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, content: @prompt.current_prompt_version.content, web_tools: "1" } }
    assert @prompt.reload.web_tools
  end

  test "editors cannot change a prompt's web tools" do
    log_in_as(create_editor_user)

    get edit_admin_prompt_path(@prompt)
    assert_select "[name='prompt[web_tools]']", count: 0

    patch admin_prompt_path(@prompt), params: { prompt: { name: @prompt.name, content: @prompt.current_prompt_version.content, web_tools: "0" } }
    assert_response :redirect
    assert @prompt.reload.web_tools
  end

  test "admin picks a prompt's model from the saved llmondemand list, without calling llmondemand" do
    LlmModel.create!(name: "qwen3:14b", display_name: "Qwen3 14B", worker_count: 3, last_offered_at: Time.current)
    log_in_as
    stub_llmarkt_config

    get edit_admin_prompt_path(@prompt)
    assert_select "select[name='prompt[llm_model]'] option[value='qwen3:14b']", text: /Qwen3 14B — qwen3:14b · 3 workers/
    assert_not_requested :get, "#{Llmarkt.api_url}/models"
  ensure
    restore_llmarkt_config
  end

  test "the model picker keeps a model missing from the saved list, and falls back to a text field without one" do
    @prompt.update!(llm_model: "retired:7b")
    log_in_as

    LlmModel.create!(name: "qwen3:14b", worker_count: 1)
    get edit_admin_prompt_path(@prompt)
    assert_select "option[value='retired:7b'][selected]", text: /not in the saved llmondemand list/

    LlmModel.delete_all
    get edit_admin_prompt_path(@prompt)
    assert_select "input[type=text][name='prompt[llm_model]'][value='retired:7b']"
    assert_select "a[href=?]", admin_settings_path
  end

  test "a prompt without a model shows its stage's model or that the stage can't run" do
    assign_prompt_models!(rewrite: nil, translate: nil)
    Prompt.find_by!(key: "rewrite_body").update!(llm_model: "qwen3:14b")
    log_in_as

    get admin_prompts_path
    assert_match "same as the rewrite task", response.body
    assert_match "translate tasks can&#39;t run", response.body
  end
end
