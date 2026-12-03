# Sends a story video or its still picture, with byte ranges: Safari and
# iPhones refuse to play a video without them.
module ServesStoryVideos
  private

  def send_story_file(path)
    return head(:not_found) unless path.file?

    status, headers, body = Rack::Files.new(nil).serving(request, path.to_s)
    self.status = status
    headers.each { |name, value| response.set_header(name, value) }
    self.content_type = path.extname == ".mp4" ? "video/mp4" : "image/jpeg"
    self.response_body = body
  end
end
