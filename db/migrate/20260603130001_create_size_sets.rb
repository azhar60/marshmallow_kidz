class CreateSizeSets < ActiveRecord::Migration[8.0]
  def change
    create_table :size_sets do |t|
      t.string  :name,   null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end

    add_index :size_sets, :name, unique: true
  end
end
