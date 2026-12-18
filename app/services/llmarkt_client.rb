# Thin HTTP client for the llmarkt (vibeearning) LLM Grid API. See
# https://llmarkt.codehospital.com/api-docs for the full spec.
#
#   POST  {api_url}/jobs                Submit a job; llmarkt POSTs the result to
#                                        the `webhook_url` we supply when done
#                                        (handled by Api::LlmCallbacksController).
#   PATCH {api_url}/jobs/{id}/priority   Bump/lower a still-pending job's priority
#                                        by a signed delta.
#   POST  {api_url}/jobs/{id}/retry      Requeue a failed job in place (same job_id).
#   GET   {api_url}/models               The models the grid currently offers.
#
# Every job carries `web_tools` (llmondemand defaults it to false): when true
# the model can look up recent information on the web (Ollama web_search /
# web_fetch, at most 12 lookups per run). Each prompt has its own admin switch
# (Prompt#web_tools); WEB_TOOLS is the fallback for a request with no prompt.
#
# Raises LlmarktClient::Error on any non-success response or transport failure;
# the caller leaves the task pending to be resubmitted later.
class LlmarktClient
  class Error < StandardError; end

  include HTTParty

  # Fallback when a request has no prompt to take the switch from.
  WEB_TOOLS = true

  # Submit a single-prompt inference job. Returns the parsed response hash,
  # e.g. { "job_id" => "uuid", "status" => "pending", "created_at" => "..." }.
  def self.submit_job(model:, prompt:, webhook_url:, tag: nil, model_match: nil, priority: nil, timeout_seconds: nil, web_tools: WEB_TOOLS)
    raise Error, "llmarkt is not configured" unless Llmarkt.enabled?

    body = {
      model:       model,
      prompt:      prompt,
      model_match: model_match || Llmarkt.model_match,
      webhook_url: webhook_url,
      web_tools:   web_tools
    }
    body[:tag] = tag if tag.present?
    body[:priority] = priority if priority.present?
    body[:timeout_seconds] = timeout_seconds if timeout_seconds.present?

    response = post(
      "#{Llmarkt.api_url}/jobs",
      headers: auth_headers,
      body:    body.to_json,
      timeout: 15
    )

    parse_response(response, "POST /jobs")
  rescue HTTParty::Error, SocketError, Timeout::Error, Errno::ECONNREFUSED, JSON::ParserError => e
    Sentry.capture_exception(e)
    raise Error, "llmarkt request error: #{e.class}: #{e.message}"
  end

  # Adjust a still-pending job's priority by a signed delta (positive raises it,
  # negative lowers it). Returns the parsed response, e.g. { "priority" => 10 }.
  # llmarkt 422s if the job is no longer pending or the delta is zero.
  def self.update_job_priority(job_id, delta)
    raise Error, "llmarkt is not configured" unless Llmarkt.enabled?

    response = patch(
      "#{Llmarkt.api_url}/jobs/#{job_id}/priority",
      headers: auth_headers,
      body:    { priority: delta }.to_json,
      timeout: 15
    )

    parse_response(response, "PATCH /jobs/#{job_id}/priority")
  rescue HTTParty::Error, SocketError, Timeout::Error, Errno::ECONNREFUSED, JSON::ParserError => e
    Sentry.capture_exception(e)
    raise Error, "llmarkt request error: #{e.class}: #{e.message}"
  end

  # Requeue a failed job in place (clears the error/worker assignment, transitions
  # back to pending; job_id is unchanged). Returns the parsed Job. llmarkt 422s if
  # the job is not in the failed state.
  def self.retry_job(job_id)
    raise Error, "llmarkt is not configured" unless Llmarkt.enabled?

    response = post(
      "#{Llmarkt.api_url}/jobs/#{job_id}/retry",
      headers: auth_headers,
      timeout: 15
    )

    parse_response(response, "POST /jobs/#{job_id}/retry")
  rescue HTTParty::Error, SocketError, Timeout::Error, Errno::ECONNREFUSED, JSON::ParserError => e
    Sentry.capture_exception(e)
    raise Error, "llmarkt request error: #{e.class}: #{e.message}"
  end

  # The grid's models, e.g. [{ "name" => "qwen3:14b", "display_name" => "Qwen3 14B",
  # "worker_count" => 3, ... }]. Saved by LlmModel.refresh_from_llmondemand!.
  def self.list_models
    raise Error, "llmarkt is not configured" unless Llmarkt.enabled?

    response = get("#{Llmarkt.api_url}/models", headers: auth_headers, timeout: 15)
    Array(parse_response(response, "GET /models"))
  rescue HTTParty::Error, SocketError, Timeout::Error, Errno::ECONNREFUSED, JSON::ParserError => e
    Sentry.capture_exception(e)
    raise Error, "llmarkt request error: #{e.class}: #{e.message}"
  end

  def self.auth_headers
    { "Authorization" => "Bearer #{Llmarkt.api_key}", "Content-Type" => "application/json" }
  end
  private_class_method :auth_headers

  def self.parse_response(response, action)
    unless response.success?
      raise Error, "llmarkt #{action} failed (#{response.code}): #{response.body.to_s[0, 300]}"
    end

    parsed = response.parsed_response
    parsed.is_a?(String) ? JSON.parse(parsed) : parsed
  end
  private_class_method :parse_response
end
