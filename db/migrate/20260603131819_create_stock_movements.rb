class CreateStockMovements < ActiveRecord::Migration[8.0]
  def change
    create_table :stock_movements do |t|
      t.references :stockable, polymorphic: true, null: false, index: true
      t.integer    :stage,     null: false
      t.integer    :quantity,  null: false
      t.decimal    :unit_cost, precision: 12, scale: 2, null: false, default: 0
      t.references :source,    polymorphic: true, null: true, index: true

      t.timestamps
    end
  end
end
