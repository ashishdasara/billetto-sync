class DropLocations < ActiveRecord::Migration[8.1]
  def up
    drop_table :locations
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
