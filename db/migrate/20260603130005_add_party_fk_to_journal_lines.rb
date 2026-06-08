class AddPartyFkToJournalLines < ActiveRecord::Migration[8.0]
  def change
    add_foreign_key :journal_lines, :parties
  end
end
