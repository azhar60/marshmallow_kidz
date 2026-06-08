class CreateJournalEntries < ActiveRecord::Migration[8.0]
  def change
    create_table :journal_entries do |t|
      t.date    :entry_date, null: false
      t.string  :memo
      t.references :source, polymorphic: true, null: true, index: true
      t.integer :status, null: false, default: 0
      t.references :reversed_by, null: true, foreign_key: { to_table: :journal_entries }
      t.timestamps
    end
  end
end
