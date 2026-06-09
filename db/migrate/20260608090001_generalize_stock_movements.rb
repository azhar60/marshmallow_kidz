class GeneralizeStockMovements < ActiveRecord::Migration[8.0]
  def up
    change_column :stock_movements, :quantity, :decimal, precision: 14, scale: 2, null: false
    add_column :stock_movements, :reversed, :boolean, null: false, default: false
    add_index  :stock_movements, :reversed
  end

  def down
    remove_index  :stock_movements, :reversed
    remove_column :stock_movements, :reversed
    change_column :stock_movements, :quantity, :integer, null: false
  end
end
