class CreateParties < ActiveRecord::Migration[8.0]
  def change
    create_table :parties do |t|
      t.string  :name,            null: false
      t.integer :party_type,      null: false
      t.integer :customer_kind,   null: true
      t.string  :phone
      t.text    :address
      t.decimal :opening_balance, precision: 12, scale: 2, null: false, default: 0
      t.boolean :active,          null: false, default: true
      t.timestamps
    end
  end
end
