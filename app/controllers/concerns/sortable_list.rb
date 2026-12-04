# Server-side sorting for paginated admin lists, driven by the ?sort=&dir=
# that ApplicationHelper#sort_link writes. Only columns named in the list
# can be sorted by, so a crafted parameter never reaches the SQL.
module SortableList
  private

  # ORDER BY for the requested column, or `default` when none (or an unknown
  # one) is asked for. `tiebreak` keeps rows with equal values in a stable
  # order across pages.
  def sort_order(columns, default:, default_dir: "desc", tiebreak: nil)
    key = columns.key?(params[:sort]) ? params[:sort] : default
    direction = %w[asc desc].include?(params[:dir]) ? params[:dir] : default_dir
    Arel.sql([ "#{columns.fetch(key)} #{direction}", tiebreak ].compact.join(", "))
  end
end
