require "rails_helper"

RSpec.describe StockMovement, type: :model do
  # ------------------------------------------------------------------ #
  # Shared fixtures                                                      #
  # ------------------------------------------------------------------ #
  let(:article) { create(:article, name: "Shirt") }
  let(:design)  { create(:design,  name: "Plain") }
  let(:size)    { create(:size,    number: 20) }
  let(:variant) { create(:product_variant, article: article, design: design, size: size) }

  # ------------------------------------------------------------------ #
  # Associations                                                         #
  # ------------------------------------------------------------------ #
  describe "associations" do
    it { is_expected.to belong_to(:stockable) }
    it { is_expected.to belong_to(:source).optional }
  end

  # ------------------------------------------------------------------ #
  # Stage enum                                                           #
  # ------------------------------------------------------------------ #
  describe "stage enum" do
    it "accepts raw" do
      mv = build(:stock_movement, stockable: variant, stage: :raw)
      expect(mv).to be_valid
      expect(mv.stage).to eq("raw")
    end

    it "accepts wip" do
      mv = build(:stock_movement, stockable: variant, stage: :wip)
      expect(mv).to be_valid
      expect(mv.stage).to eq("wip")
    end

    it "accepts finished" do
      mv = build(:stock_movement, stockable: variant, stage: :finished)
      expect(mv).to be_valid
      expect(mv.stage).to eq("finished")
    end
  end

  # ------------------------------------------------------------------ #
  # Validations                                                          #
  # ------------------------------------------------------------------ #
  describe "validations" do
    it "is valid with a non-zero quantity and non-negative unit_cost" do
      mv = build(:stock_movement, stockable: variant, quantity: 10, unit_cost: 480)
      expect(mv).to be_valid
    end

    it "is invalid when quantity is zero" do
      mv = build(:stock_movement, stockable: variant, quantity: 0)
      expect(mv).not_to be_valid
      expect(mv.errors[:quantity]).to be_present
    end

    it "is valid with a negative (outbound) quantity" do
      mv = build(:stock_movement, stockable: variant, quantity: -5, unit_cost: 0)
      expect(mv).to be_valid
    end

    it "is invalid when unit_cost is negative" do
      mv = build(:stock_movement, stockable: variant, quantity: 10, unit_cost: -1)
      expect(mv).not_to be_valid
      expect(mv.errors[:unit_cost]).to be_present
    end

    it "is valid when unit_cost is zero" do
      mv = build(:stock_movement, stockable: variant, quantity: -10, unit_cost: 0)
      expect(mv).to be_valid
    end

    it "is valid when unit_cost is a positive decimal" do
      mv = build(:stock_movement, stockable: variant, quantity: 1, unit_cost: BigDecimal("123.45"))
      expect(mv).to be_valid
    end
  end

  # ------------------------------------------------------------------ #
  # Polymorphic stockable                                                #
  # ------------------------------------------------------------------ #
  describe "polymorphic stockable" do
    it "stores stockable_type as ProductVariant" do
      mv = create(:stock_movement, stockable: variant, quantity: 10, unit_cost: 100)
      expect(mv.stockable_type).to eq("ProductVariant")
      expect(mv.stockable).to eq(variant)
    end
  end

  # ------------------------------------------------------------------ #
  # Optional polymorphic source                                          #
  # ------------------------------------------------------------------ #
  describe "optional source" do
    it "is valid without a source" do
      mv = build(:stock_movement, stockable: variant, quantity: 10, unit_cost: 100, source: nil)
      expect(mv).to be_valid
    end
  end

  # ------------------------------------------------------------------ #
  # Phase B: fractional quantity (raw materials in yards/meters)         #
  # ------------------------------------------------------------------ #
  describe "fractional quantity" do
    it "stores and round-trips a decimal quantity" do
      mv = create(:stock_movement, stockable: variant, quantity: BigDecimal("150.5"), unit_cost: 500)
      expect(mv.reload.quantity).to eq(BigDecimal("150.5"))
    end
  end

  # ------------------------------------------------------------------ #
  # Phase B: consumable stage                                            #
  # ------------------------------------------------------------------ #
  describe "consumable stage" do
    it "accepts consumable" do
      mv = build(:stock_movement, stockable: variant, stage: :consumable)
      expect(mv).to be_valid
      expect(mv.stage).to eq("consumable")
    end
  end

  # ------------------------------------------------------------------ #
  # Phase B: reversed flag + active/reversed scopes                      #
  # ------------------------------------------------------------------ #
  describe "reversed flag and scopes" do
    it "defaults reversed to false" do
      mv = create(:stock_movement, stockable: variant)
      expect(mv.reversed).to be false
    end

    it "active scope excludes reversed movements; reversed scope returns them" do
      live    = create(:stock_movement, stockable: variant, quantity: 10)
      voided  = create(:stock_movement, stockable: variant, quantity: 5, reversed: true)
      expect(StockMovement.active).to include(live)
      expect(StockMovement.active).not_to include(voided)
      expect(StockMovement.reversed).to include(voided)
      expect(StockMovement.reversed).not_to include(live)
    end
  end
end
