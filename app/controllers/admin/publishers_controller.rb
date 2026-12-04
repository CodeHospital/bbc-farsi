# News publishers: names (English and Persian), home page and country, used
# for hashtags, the "read the original" link, story pictures and RSS.
class Admin::PublishersController < Admin::BaseController
  before_action :require_admin!
  before_action :set_publisher, only: %i[edit update destroy]

  def index
    @publishers = NewsPublisher.left_joins(:feeds).group(:id).select("news_publishers.*, COUNT(feeds.id) AS feeds_count").order(:name)
  end

  def new
    @publisher = NewsPublisher.new
  end

  def create
    @publisher = NewsPublisher.new(publisher_params)
    if @publisher.save
      redirect_to admin_publishers_path, notice: "Publisher #{@publisher.name} added."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit; end

  def update
    if @publisher.update(publisher_params)
      redirect_to admin_publishers_path, notice: "Publisher #{@publisher.name} updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # Only a publisher no feed uses.
  def destroy
    if @publisher.destroy
      redirect_to admin_publishers_path, notice: "Publisher #{@publisher.name} removed."
    else
      redirect_to admin_publishers_path, alert: "#{@publisher.name} still has feeds; move them to another publisher first."
    end
  end

  private

  def set_publisher = @publisher = NewsPublisher.find(params[:id])
  def publisher_params = params.require(:news_publisher).permit(:name, :name_fa, :domain, :url, :country_code)
end
