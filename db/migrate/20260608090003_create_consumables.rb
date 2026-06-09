class CreateConsumables < ActiveRecord::Migration[8.0]
  def change
    create_table :consumables do |t|
      t.integer :kind, null: false
      t.integer :on_hand_qty, null: false, default: 0
      t.decimal :avg_cost, precision: 12, scale: 2, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :consumables, :kind, unique: true
  end
end
