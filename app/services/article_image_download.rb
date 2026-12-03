require "resolv"
require "ipaddr"

# Downloads an article's stored lead image. Only fetches the URL already saved
# on the article, and refuses hosts that resolve to private/internal addresses,
# non-image responses and anything over MAX_IMAGE_BYTES.
module ArticleImageDownload
  MAX_IMAGE_BYTES = 10.megabytes
  REQUEST_TIMEOUT = 10 # seconds

  Image = Data.define(:bytes, :content_type)

  module_function

  # nil when the article has no image at a safe address.
  def safe_uri(article)
    image_url = ArticleImageFetcher.stored_image_url(article)
    return if image_url.blank?

    image_uri = URI.parse(image_url)
    return unless image_uri.is_a?(URI::HTTP) && image_uri.host.present?

    addresses = Resolv.getaddresses(image_uri.host)
    return if addresses.empty? || addresses.any? { |address| internal_address?(address) }

    image_uri
  rescue URI::InvalidURIError, IPAddr::InvalidAddressError
    nil
  end

  # nil when the source doesn't answer with a usable image. Raises on network errors.
  def fetch(image_uri)
    response = HTTParty.get(image_uri.to_s, timeout: REQUEST_TIMEOUT, follow_redirects: false,
                            headers: { "User-Agent" => "Mozilla/5.0 (compatible; khabarestan/1.0)" })
    content_type = response.headers["content-type"].to_s.split(";").first.to_s.strip
    bytes = response.body.to_s
    return unless response.success? && content_type.start_with?("image/") && bytes.bytesize <= MAX_IMAGE_BYTES

    Image.new(bytes:, content_type:)
  end

  def internal_address?(address)
    ip_address = IPAddr.new(address)
    ip_address.private? || ip_address.loopback? || ip_address.link_local? || ip_address.to_s == "0.0.0.0" || ip_address.to_s == "::"
  end
end
