require "rails_helper"

RSpec.describe Consumable, type: :model do
  describe "kind enum" do
    it "supports card, label, tag" do
      expect(build(:consumable, kind: :card)).to be_valid
      expect(build(:consumable, kind: :label)).to be_valid
      expect(build(:consumable, kind: :tag)).to be_valid
    end

    it "validates uniqueness of kind" do
      create(:consumable, kind: :card)
      expect(build(:consumable, kind: :card)).not_to be_valid
    end
  end

  describe "Stockable concern" do
    it "blends weighted-average unit cost via apply_movement! (consumable stage)" do
      c = create(:consumable, kind: :card)
      c.apply_movement!(quantity: 5000, unit_cost: 4, stage: :consumable)
      c.reload
      expect(c.on_hand_qty).to eq(5000)
      expect(c.avg_cost).to eq(BigDecimal("4.00"))
    end
  end

  describe ".branding_cost_per_garment" do
    it "sums the card + label + tag average unit costs" do
      create(:consumable, kind: :card,  avg_cost: 4)
      create(:consumable, kind: :label, avg_cost: 3)
      create(:consumable, kind: :tag,   avg_cost: 3)
      expect(Consumable.branding_cost_per_garment).to eq(BigDecimal("10"))
    end

    it "is zero when no consumables exist" do
      expect(Consumable.branding_cost_per_garment).to eq(0)
    end
  end
end
