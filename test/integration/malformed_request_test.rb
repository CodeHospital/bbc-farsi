require "test_helper"

# Junk requests (scanners, broken clients) whose body Rack can't parse must
# get a 400, not a 500 that is reported to Sentry. Seen in production as
# Rack::Multipart::BoundaryTooLongError on POST https://worker.khabarestan.com/.
class MalformedRequestTest < ActionDispatch::IntegrationTest
  test "a multipart POST whose boundary never appears gets a 400" do
    junk_body = "x" * 20_000 # longer than Rack's boundary search limit
    post worker_root_path, params: junk_body,
                           headers: { "CONTENT_TYPE" => "multipart/form-data; boundary=----never-sent" }

    assert_response :bad_request
  end

  # PATCH bodies skip Rack::MethodOverride; Rails would parse them in the app
  # and fail again rendering the error page (500).
  test "an unparseable PATCH body to a controller gets a 400" do
    Prompt.seed_defaults!
    log_in_as
    junk_body = "x" * 20_000
    patch admin_prompt_path(Prompt.first), params: junk_body,
                                           headers: { "CONTENT_TYPE" => "multipart/form-data; boundary=----never-sent" }

    assert_response :bad_request
  end
end
