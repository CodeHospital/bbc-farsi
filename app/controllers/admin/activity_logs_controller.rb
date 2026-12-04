# System-wide "who did what" audit trail, backed by PaperTrail::Version —
# every create/update/destroy on a tracked model (Articles, Rewrites,
# Translations, Feeds, Telegram channels, Ollama servers, Users).
class Admin::ActivityLogsController < Admin::BaseController
  before_action :require_admin!
  include Pagy::Method
  include SortableList

  SORT_COLUMNS = {
    "time" => "versions.created_at", "actor" => "versions.whodunnit", "model" => "versions.item_type",
    "event" => "versions.event", "record" => "versions.item_id"
  }.freeze

  def index
    scope = PaperTrail::Version.order(sort_order(SORT_COLUMNS, default: "time", tiebreak: "versions.id DESC"))
    @item_types = PaperTrail::Version.distinct.order(:item_type).pluck(:item_type)
    scope = scope.where(item_type: params[:item_type]) if params[:item_type].present?
    scope = scope.where(whodunnit: params[:whodunnit]) if params[:whodunnit].present?

    @users = User.order(:username)
    @pagy, @versions = pagy(scope)
  end
end
