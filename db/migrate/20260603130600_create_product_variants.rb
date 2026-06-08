class CreateProductVariants < ActiveRecord::Migration[8.0]
  def change
    create_table :product_variants do |t|
      t.references :article, null: false, foreign_key: true
      t.references :design,  null: false, foreign_key: true
      t.references :size,    null: false, foreign_key: true
      t.references :color,   null: true,  foreign_key: true

      t.integer :source_type, null: false, default: 0
      t.string  :label
      t.string  :internal_code

      t.decimal :sale_price,  precision: 12, scale: 2
      t.decimal :avg_cost,    precision: 12, scale: 2, null: false, default: 0
      t.integer :on_hand_qty, null: false, default: 0
      t.boolean :active,      null: false, default: true

      t.timestamps
    end

    # Partial unique index: enforce uniqueness when color IS set
    add_index :product_variants,
              [ :article_id, :design_id, :color_id, :size_id ],
              unique: true,
              where: "color_id IS NOT NULL",
              name: "idx_product_variants_unique_with_color"

    # Partial unique index: enforce uniqueness when color IS NULL
    add_index :product_variants,
              [ :article_id, :design_id, :size_id ],
              unique: true,
              where: "color_id IS NULL",
              name: "idx_product_variants_unique_no_color"

    add_index :product_variants, :internal_code, unique: true
  end
end
