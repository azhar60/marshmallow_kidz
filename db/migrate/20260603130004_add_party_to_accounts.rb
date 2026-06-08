class AddPartyToAccounts < ActiveRecord::Migration[8.0]
  def change
    add_reference :accounts, :party, null: true, foreign_key: true
  end
end
