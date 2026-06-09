require "rails_helper"

RSpec.describe PurchaseLine, type: :model do
  let(:purchase)     { create(:purchase) }
  let(:raw_material) { create(:raw_material) }

  it { is_expected.to belong_to(:purchase) }
  it { is_expected.to belong_to(:stockable) }

  it "computes line_total from quantity * unit_cost before validation" do
    line = purchase.lines.create!(stockable: raw_material, quantity: 150, unit_cost: 500)
    expect(line.line_total).to eq(BigDecimal("75000"))
  end

  it "rejects a zero quantity" do
    line = purchase.lines.build(stockable: raw_material, quantity: 0, unit_cost: 500)
    expect(line).not_to be_valid
  end
end
