class CreateJournalLines < ActiveRecord::Migration[8.0]
  def change
    create_table :journal_lines do |t|
      t.references :journal_entry, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true
      t.references :party, null: true, index: true   # FK DEFERRED to Task 11 (parties table not created yet)
      t.decimal :debit,  precision: 14, scale: 2, null: false, default: 0
      t.decimal :credit, precision: 14, scale: 2, null: false, default: 0
      t.timestamps
    end
  end
end
