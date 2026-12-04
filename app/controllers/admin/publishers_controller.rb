# News publishers: names (English and Persian), home page and country, used
# for hashtags, the "read the original" link, story pictures and RSS. A
# publisher's page also manages its feeds.
class Admin::PublishersController < Admin::BaseController
  include FeedRowStats

  before_action :require_admin!
  before_action :set_publisher, only: %i[show edit update destroy]

  def index
    @publishers = NewsPublisher.order(:name).to_a
    @feed_counts = Feed.group(:publisher_id, :enabled).count
    articles = Article.joins(:feed).group("feeds.publisher_id")
    @article_counts = articles.count
    @latest_article_at = articles.maximum("articles.published_at")
    @country_counts = @publishers.group_by { |publisher| publisher.country_code.presence }.transform_values(&:size)
    @missing_fa_count = @publishers.count { |publisher| publisher.name_fa.blank? }
  end

  def show
    @feeds = @publisher.feeds.includes(:autopost_target_channels, :publisher).order(:name).to_a
    @autopost_channel_options = TelegramChannel.order(:name).to_a
    load_row_stats(@feeds.map(&:id))
  end

  def new
    @publisher = NewsPublisher.new
  end

  def create
    @publisher = NewsPublisher.new(publisher_params)
    if @publisher.save
      redirect_to admin_publisher_path(@publisher), notice: "Publisher #{@publisher.name} added."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit; end

  def update
    if @publisher.update(publisher_params)
      redirect_to admin_publisher_path(@publisher), notice: "Publisher #{@publisher.name} updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # Only a publisher no feed uses.
  def destroy
    if @publisher.destroy
      redirect_to admin_publishers_path, notice: "Publisher #{@publisher.name} removed."
    else
      redirect_to admin_publisher_path(@publisher), alert: "#{@publisher.name} still has feeds; move them to another publisher first."
    end
  end

  private

  def set_publisher = @publisher = NewsPublisher.find(params[:id])
  def publisher_params = params.require(:news_publisher).permit(:name, :name_fa, :domain, :url, :country_code)
end
