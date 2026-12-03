# Serves an article's lead image from our own public host:
# GET /media/articles/:id/image
#
# TikTok's Content Posting API only pulls images from URL prefixes verified in
# the TikTok developer portal, and we can't verify the publishers' CDNs — so
# TiktokPoster points TikTok here instead (see TiktokPoster.public_image_url).
#
# Only proxies the image URL already stored on the article (never one taken
# from the request); ArticleImageDownload keeps it off the internal network.
class ArticleImagesController < ApplicationController
  def show
    article   = Article.find(params[:id])
    image_uri = ArticleImageDownload.safe_uri(article)
    return head(:not_found) unless image_uri

    image = ArticleImageDownload.fetch(image_uri)
    return head(:bad_gateway) unless image

    expires_in 1.day, public: true
    send_data image.bytes, type: image.content_type, disposition: "inline"
  rescue ActiveRecord::RecordNotFound
    head :not_found
  rescue StandardError => e
    Rails.logger.warn "ArticleImagesController: image for article #{params[:id]} failed: #{e.message}"
    head :bad_gateway
  end
end
