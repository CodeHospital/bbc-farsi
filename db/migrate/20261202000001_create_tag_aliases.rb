# Names a tag used to have. Tagging with one of them resolves to the tag's
# current name (see Tag.resolve). Renames made before this table existed are
# recovered from the PaperTrail history.
class CreateTagAliases < ActiveRecord::Migration[8.0]
  def up
    create_table :tag_aliases do |t|
      t.references :tag, null: false, foreign_key: true
      t.string :language, null: false, limit: 2
      t.string :name, null: false
      t.timestamps
    end
    add_index :tag_aliases, %i[language name], unique: true

    TagAlias.reset_column_information
    TagAlias.backfill_from_history!
  end

  def down
    drop_table :tag_aliases
  end
end
