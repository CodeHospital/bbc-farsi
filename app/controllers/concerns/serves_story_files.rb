# Sends a story zip or its cover picture, with byte ranges so a broken
# download can continue. A zip is saved under `filename`.
module ServesStoryFiles
  private

  def send_story_file(path, filename: nil)
    return head(:not_found) unless path.file?

    status, headers, body = Rack::Files.new(nil).serving(request, path.to_s)
    self.status = status
    headers.each { |name, value| response.set_header(name, value) }
    self.content_type = path.extname == ".zip" ? "application/zip" : "image/jpeg"
    response.set_header("Content-Disposition", ActionDispatch::Http::ContentDisposition.format(disposition: "attachment", filename:)) if filename
    self.response_body = body
  end
end
