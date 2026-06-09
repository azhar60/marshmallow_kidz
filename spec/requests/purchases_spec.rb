require "rails_helper"

RSpec.describe "Purchases", type: :request do
  let(:owner)    { create(:user, :owner, password: "password123") }
  let(:supplier) { create(:party, :material_supplier) }

  before do
    ChartOfAccounts.seed!
    Consumables.seed!
    sign_in(owner)
  end

  describe "POST /purchases" do
    it "records a raw-material purchase and updates raw stock" do
      expect {
        post purchases_path, params: { purchase: {
          purchase_type: "raw_material", supplier_id: supplier.id, purchase_date: Date.current.to_s,
          paid_cash: 10_000, paid_bank: 10_000,
          raw_material_name: "Double Tone Fabric", raw_material_unit: "yard",
          quantity: 150, unit_cost: 500
        } }
      }.to change(Purchase, :count).by(1)

      expect(response).to redirect_to(inventory_path)
      expect(RawMaterial.find_by(name: "Double Tone Fabric").on_hand_qty).to eq(150)
    end

    it "records a consumable purchase" do
      post purchases_path, params: { purchase: {
        purchase_type: "consumable", supplier_id: supplier.id, purchase_date: Date.current.to_s,
        paid_cash: 35_000,
        items: [
          { kind: "card",  quantity: 5000, total_cost: 20_000 },
          { kind: "label", quantity: 3000, total_cost: 9_000 },
          { kind: "tag",   quantity: 2000, total_cost: 6_000 }
        ]
      } }

      expect(response).to redirect_to(inventory_path)
      expect(Consumable.find_by(kind: :card).on_hand_qty).to eq(5000)
    end

    it "records a finished-goods own-label purchase" do
      Consumable.find_by(kind: :card).apply_movement!(quantity: 100, unit_cost: 4, stage: :consumable)
      Consumable.find_by(kind: :label).apply_movement!(quantity: 100, unit_cost: 3, stage: :consumable)
      Consumable.find_by(kind: :tag).apply_movement!(quantity: 100, unit_cost: 3, stage: :consumable)
      article = create(:article, name: "Shirt")
      design  = create(:design,  name: "Plain")
      size    = create(:size,    number: 20)
      fg      = create(:party, :fg_supplier)

      post purchases_path, params: { purchase: {
        purchase_type: "finished_goods", supplier_id: fg.id, purchase_date: Date.current.to_s,
        finished_source: "own_label", paid_cash: 4_500,
        article_id: article.id, design_id: design.id, price: 450,
        colors: [ { color_id: "", lines: [ { size_id: size.id, quantity: 10 } ] } ]
      } }

      expect(response).to redirect_to(inventory_path)
      variant = ProductVariant.find_by(article: article, design: design, size: size, color: nil)
      expect(variant.on_hand_qty).to eq(10)
      expect(variant.avg_cost).to eq(BigDecimal("460.00"))
    end
  end

  describe "POST /purchases/:purchase_id/cancellation (void)" do
    it "voids the purchase" do
      purchase = Purchase.record!(
        supplier: supplier, purchase_date: Date.current, purchase_type: :raw_material,
        paid_cash: 0, raw_material: { name: "Fabric", unit: :yard }, quantity: 10, unit_cost: 100
      )

      post purchase_cancellation_path(purchase)

      expect(response).to redirect_to(inventory_path)
      expect(purchase.reload).to be_cancelled
    end
  end
end
