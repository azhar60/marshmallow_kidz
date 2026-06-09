class CreatePurchases < ActiveRecord::Migration[8.0]
  def change
    create_table :purchases do |t|
      t.references :supplier, null: false, foreign_key: { to_table: :parties }
      t.date    :purchase_date, null: false
      t.integer :purchase_type, null: false
      t.integer :status, null: false, default: 0
      t.integer :finished_source
      t.decimal :paid_cash, precision: 12, scale: 2, null: false, default: 0
      t.decimal :paid_bank, precision: 12, scale: 2, null: false, default: 0
      t.string  :notes
      t.timestamps
    end
  end
end
