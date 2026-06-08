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
end
