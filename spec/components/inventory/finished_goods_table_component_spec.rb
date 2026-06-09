require "rails_helper"

RSpec.describe Inventory::FinishedGoodsTableComponent, type: :component do
  let(:article) { create(:article, name: "Shirt") }
  let(:design)  { create(:design,  name: "Plain") }
  let(:size)    { create(:size,    number: 20) }
  let(:variant) do
    v = create(:product_variant, article: article, design: design, size: size,
               color: nil, sale_price: 480, source_type: :purchased_no_label)
    v.update_columns(on_hand_qty: 79, avg_cost: 485)
    v
  end

  it "renders the variant row with article, quantity and source" do
    render_inline(described_class.new(variants: [ variant ], show_costs: true))
    expect(page).to have_text("Shirt")
    expect(page).to have_text("79")
    expect(page).to have_text("Purchased · no label")
  end

  it "shows the Avg Cost column for owner (show_costs: true)" do
    render_inline(described_class.new(variants: [ variant ], show_costs: true))
    expect(page).to have_text("Avg Cost")
    expect(page).to have_text("485")
  end

  it "hides the Avg Cost column for sales (show_costs: false)" do
    render_inline(described_class.new(variants: [ variant ], show_costs: false))
    expect(page).not_to have_text("Avg Cost")
  end

  it "renders an empty-state row when there are no variants" do
    render_inline(described_class.new(variants: [], show_costs: true))
    expect(page).to have_text("No finished goods yet.")
  end
end
