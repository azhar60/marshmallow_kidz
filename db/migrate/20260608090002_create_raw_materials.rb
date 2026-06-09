class CreateRawMaterials < ActiveRecord::Migration[8.0]
  def change
    create_table :raw_materials do |t|
      t.string  :name, null: false
      t.integer :unit, null: false
      t.decimal :on_hand_qty, precision: 14, scale: 2, null: false, default: 0
      t.decimal :avg_cost,    precision: 12, scale: 2, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :raw_materials, :name, unique: true
  end
end
