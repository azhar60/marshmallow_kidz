class CreatePurchaseLines < ActiveRecord::Migration[8.0]
  def change
    create_table :purchase_lines do |t|
      t.references :purchase, null: false, foreign_key: true
      t.references :stockable, polymorphic: true, null: false
      t.decimal :quantity,   precision: 14, scale: 2, null: false
      t.decimal :unit_cost,  precision: 12, scale: 2, null: false
      t.decimal :line_total, precision: 14, scale: 2, null: false
      t.timestamps
    end
  end
end
