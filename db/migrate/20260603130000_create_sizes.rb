class CreateSizes < ActiveRecord::Migration[8.0]
  def change
    create_table :sizes do |t|
      t.integer :number, null: false
      t.string  :age_range
      t.decimal :length,  precision: 5, scale: 2
      t.decimal :chest,   precision: 5, scale: 2
      t.decimal :sleeve,  precision: 5, scale: 2
      t.decimal :neck,    precision: 5, scale: 2
      t.boolean :active,  null: false, default: true
      t.timestamps
    end

    add_index :sizes, :number, unique: true
  end
end
