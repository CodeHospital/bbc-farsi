# Answers 400 Bad Request when Rack can't parse a request's form body, instead
# of a 500 that is reported to Sentry.
#
# Junk multipart from scanners (Rack::Multipart::BoundaryTooLongError, seen on
# POST https://worker.khabarestan.com/) slipped through two gaps:
#   * Rack::MethodOverride reads every POST's form body (for `_method`) before
#     ActionDispatch::ShowExceptions and rescues only some of Rack's errors, so
#     the error reached Puma as a 500.
#   * For other methods (PATCH, PUT, …) Rails parses the body in the app, but
#     Rails 8.0 only turns its own ParamError into ActionController::BadRequest;
#     the error page then re-parses the params, fails again and falls back to 500.
#
# So the form body is parsed here, first, and every Rack::BadRequest error
# (bad boundary, empty body, too many parts, query limits) becomes a 400.
# Rack caches the parse in env, so nothing is parsed twice. Inserted just
# before Rack::MethodOverride (config/application.rb).
class RejectUnparseableRequests
  BAD_REQUEST_RESPONSE_BODY = "Bad Request\n".freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    parse_form_body(env)
    @app.call(env)
  rescue Rack::BadRequest => error
    Rails.logger.warn("Rejected unparseable request #{env['REQUEST_METHOD']} #{env['PATH_INFO']}: #{error.class}: #{error.message}")
    [ 400, { "content-type" => "text/plain; charset=utf-8" }, [ BAD_REQUEST_RESPONSE_BODY ] ]
  end

  private

  def parse_form_body(env)
    request = Rack::Request.new(env)
    request.POST if request.form_data? || request.parseable_data?
  end
end
