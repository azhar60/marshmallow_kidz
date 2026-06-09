require "rails_helper"

RSpec.describe Inventory::ConsumablesPanelComponent, type: :component do
  it "renders consumable rows and the derived per-garment branding cost" do
    card = create(:consumable, kind: :card, avg_cost: 4)

    render_inline(described_class.new(consumables: [ card ], branding_cost: BigDecimal("10")))

    expect(page).to have_text("Card")
    expect(page).to have_text("Rs 4.00")
    expect(page).to have_text("Branding cost / garment")
    expect(page).to have_text("Rs 10.00")
  end
end
