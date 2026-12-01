class AddCategoryNameAndLocationToEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :category_name, :string, null: false, default: "" unless column_exists?(:events, :category_name)
    add_column :events, :location_name, :text, null: false, default: "" unless column_exists?(:events, :location_name)
  end
end
