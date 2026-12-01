class DropCategoriesTable < ActiveRecord::Migration[8.1]
  def up
    orphaned = select_value(<<~SQL).to_i
      SELECT COUNT(*) FROM categories
      WHERE NOT EXISTS (SELECT 1 FROM events WHERE events.category_id = categories.id)
    SQL
    raise "Cannot drop categories with no associated events; preserve them before migrating" if orphaned.positive?

    add_column :events, :category_name, :text
    execute <<~SQL
      UPDATE events
      SET category_name = concat_ws(', ',
        NULLIF(btrim(categories.category_name), ''),
        NULLIF(btrim(categories.category_localized), ''),
        NULLIF(btrim(categories.subcategory), ''),
        NULLIF(btrim(categories.subcategory_localized), ''),
        NULLIF(btrim(categories.category_type), ''),
        NULLIF(btrim(categories.category_type_localized), '')
      )
      FROM categories
      WHERE events.category_id = categories.id
    SQL
    remove_reference :events, :category, foreign_key: true
    drop_table :categories
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
