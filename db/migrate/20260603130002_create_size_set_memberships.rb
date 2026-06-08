class CreateSizeSetMemberships < ActiveRecord::Migration[8.0]
  def change
    create_table :size_set_memberships do |t|
      t.references :size_set, null: false, foreign_key: true
      t.references :size,     null: false, foreign_key: true
      t.timestamps
    end

    add_index :size_set_memberships, [ :size_set_id, :size_id ], unique: true
  end
end
