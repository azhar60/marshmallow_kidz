require "rails_helper"

RSpec.describe RawMaterial, type: :model do
  describe "validations" do
    it "requires a name" do
      expect(build(:raw_material, name: nil)).not_to be_valid
    end

    it "validates uniqueness of name" do
      create(:raw_material, name: "Double Tone Fabric")
      expect(build(:raw_material, name: "Double Tone Fabric")).not_to be_valid
    end
  end

  describe "unit enum" do
    it "supports yard and meter (and other BOM units)" do
      expect(build(:raw_material, unit: :yard)).to be_valid
      expect(build(:raw_material, unit: :meter)).to be_valid
      expect(build(:raw_material, unit: :piece)).to be_valid
    end
  end

  describe "defaults & decimal quantity" do
    it "stores a fractional on_hand_qty" do
      rm = create(:raw_material, on_hand_qty: BigDecimal("150.5"))
      expect(rm.reload.on_hand_qty).to eq(BigDecimal("150.5"))
    end

    it "defaults avg_cost to 0 and active to true" do
      expect(RawMaterial.new.avg_cost).to eq(0)
      expect(RawMaterial.new.active).to be true
    end
  end

  describe "active scope" do
    it "returns only active materials" do
      live     = create(:raw_material, name: "Active", active: true)
      inactive = create(:raw_material, name: "Inactive", active: false)
      expect(RawMaterial.active).to include(live)
      expect(RawMaterial.active).not_to include(inactive)
    end
  end

  describe "Stockable concern" do
    it "blends weighted-average cost via apply_movement! (raw stage)" do
      rm = create(:raw_material, unit: :yard)
      rm.apply_movement!(quantity: BigDecimal("150"), unit_cost: 500, stage: :raw)
      rm.apply_movement!(quantity: BigDecimal("50"),  unit_cost: 540, stage: :raw)
      rm.reload
      expect(rm.on_hand_qty).to eq(BigDecimal("200"))
      # (150*500 + 50*540) / 200 = (75000 + 27000) / 200 = 510.00
      expect(rm.avg_cost).to eq(BigDecimal("510.00"))
    end
  end

  describe ".find_or_create_for" do
    it "creates one row and returns the same row on repeat" do
      a = RawMaterial.find_or_create_for(name: "Cotton Lawn", unit: :meter)
      b = RawMaterial.find_or_create_for(name: "Cotton Lawn", unit: :meter)
      expect(a.id).to eq(b.id)
      expect(RawMaterial.where(name: "Cotton Lawn").count).to eq(1)
    end

    it "matches whitespace-normalized names" do
      a = RawMaterial.find_or_create_for(name: "Double Tone Fabric", unit: :yard)
      b = RawMaterial.find_or_create_for(name: "  Double   Tone Fabric ", unit: :yard)
      expect(b.id).to eq(a.id)
    end
  end
end
