class CreateAccounts < ActiveRecord::Migration[8.0]
  def change
    create_table :accounts do |t|
      t.string  :name, null: false
      t.string  :code, null: false
      t.integer :account_type, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :accounts, :code, unique: true
  end
end
