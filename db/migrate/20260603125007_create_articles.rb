class CreateArticles < ActiveRecord::Migration[8.0]
  def change
    create_table :articles do |t|
      t.string  :name,   null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :articles, :name, unique: true
  end
end
