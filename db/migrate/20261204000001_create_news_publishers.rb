# Publishers move from code constants into a table, and every feed is linked
# to one: from the catalogs where the feed is in them, else from its host.
class CreateNewsPublishers < ActiveRecord::Migration[8.0]
  def up
    create_table :news_publishers do |t|
      t.string :name, null: false
      t.string :name_fa
      t.string :domain
      t.string :url
      t.string :country_code, limit: 2
      t.timestamps
      t.index :name, unique: true
    end
    add_reference :feeds, :publisher, foreign_key: { to_table: :news_publishers }

    Feed.reset_column_information
    NewsPublisher.reset_column_information
    Feed.find_each do |feed|
      publisher = NewsPublisher.for_feed(feed)
      publisher.save! if publisher.new_record?
      feed.update_columns(publisher_id: publisher.id)
    end
    missing = Feed.where(publisher_id: nil).pluck(:id)
    raise "feeds without a publisher: #{missing.inspect}" if missing.any?

    change_column_null :feeds, :publisher_id, false
  end

  def down
    remove_reference :feeds, :publisher, foreign_key: { to_table: :news_publishers }
    drop_table :news_publishers
  end
end
