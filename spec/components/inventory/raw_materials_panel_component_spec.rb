require "rails_helper"

RSpec.describe Inventory::RawMaterialsPanelComponent, type: :component do
  it "renders raw material rows with on-hand quantity and cost" do
    rm = create(:raw_material, name: "Double Tone Fabric", unit: :yard)
    rm.update_columns(on_hand_qty: 150, avg_cost: 500)

    render_inline(described_class.new(materials: [ rm ]))

    expect(page).to have_text("Double Tone Fabric")
    expect(page).to have_text("150")
    expect(page).to have_text("Rs 500.00")
  end

  it "renders an empty state when there are no materials" do
    render_inline(described_class.new(materials: []))
    expect(page).to have_text("No raw materials yet.")
  end
end
