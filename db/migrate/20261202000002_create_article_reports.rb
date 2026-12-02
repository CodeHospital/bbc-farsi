# Anonymous reader reports. Deliberately no IP, cookie or user-agent columns.
class CreateArticleReports < ActiveRecord::Migration[8.0]
  def change
    create_table :article_reports do |t|
      t.references :article, null: false, foreign_key: true
      t.string :reason, null: false
      t.text :details
      t.string :edition, limit: 2, null: false, default: "fa"
      t.string :status, null: false, default: "open"
      t.references :reviewer, foreign_key: { to_table: :users }
      t.datetime :reviewed_at
      t.timestamps
    end
    add_index :article_reports, %i[status created_at]
  end
end
