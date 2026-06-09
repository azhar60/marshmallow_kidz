# frozen_string_literal: true

require "rails_helper"

# End-to-end purchasing flows through the Inventory screen.
#
# Uses rack_test: the forms are server-rendered with named fields (the modal /
# searchable-dropdown / stock-builder controllers are progressive enhancements),
# so the journeys are fully exercised without Chrome/Selenium. rack_test ignores
# the modals' CSS-class hiding, so the form fields are reachable directly.
RSpec.describe "Purchasing", type: :system do
  before do
    driven_by(:rack_test)
    ChartOfAccounts.seed!
    Consumables.seed!
  end

  let(:owner) { create(:user, :owner, username: "owner_buy", password: "password123") }
  let(:sales) { create(:user, username: "sales_view", password: "password123") }

  def log_in_as(user)
    visit new_session_path
    fill_in "username", with: user.username
    fill_in "password", with: "password123"
    click_button "Sign in"
  end

  describe "owner buys fabric" do
    let!(:supplier) { create(:party, :material_supplier, name: "Fabric House") }

    it "records the purchase and shows the fabric in the Raw Materials panel" do
      log_in_as(owner)
      visit inventory_path

      within "#modal-fabric" do
        select "Fabric House", from: "Supplier"
        fill_in "Material", with: "Lawn Fabric"
        select "yard", from: "Unit"
        fill_in "Quantity", with: "100"
        fill_in "Rate / unit", with: "200"
        fill_in "Paid in cash", with: "20000"
        click_button "Save Fabric Purchase"
      end

      expect(page).to have_content("Purchase recorded.")
      expect(page).to have_content("Lawn Fabric")
      expect(RawMaterial.find_by(name: "Lawn Fabric").on_hand_qty).to eq(100)
    end
  end

  describe "owner adds purchased finished stock (no-label)" do
    let!(:fg_supplier) { create(:party, :fg_supplier, name: "Garment Traders") }
    let!(:article)     { create(:article, name: "Shirt") }
    let!(:design)      { create(:design,  name: "Plain") }
    let!(:sizes)       { [ 18, 20, 22 ].map { |n| create(:size, number: n) } }

    it "creates the variant and shows it in the finished-goods table" do
      log_in_as(owner)
      visit inventory_path

      within "#modal-finished" do
        select "Garment Traders", from: "Supplier"
        select "Shirt", from: "Article"
        select "Plain", from: "Design"
        select "No label", from: "Branding"
        fill_in "Price / piece", with: "600"
        fill_in "Size 20", with: "12"
        click_button "Save Finished Stock"
      end

      expect(page).to have_content("Purchase recorded.")
      variant = ProductVariant.find_by(article: article, design: design, color: nil)
      expect(variant.on_hand_qty).to eq(12)
      expect(variant.avg_cost).to eq(BigDecimal("600.00"))
    end
  end

  describe "owner voids a purchase" do
    let!(:supplier) { create(:party, :material_supplier, name: "Fabric House") }

    it "reverses the purchase and restores stock" do
      Purchase.record!(
        supplier: supplier, purchase_date: Date.current, purchase_type: :raw_material,
        paid_cash: 0, raw_material: { name: "Voidable Fabric", unit: :yard }, quantity: 50, unit_cost: 100
      )

      log_in_as(owner)
      visit inventory_path
      expect(RawMaterial.find_by(name: "Voidable Fabric").on_hand_qty).to eq(50)

      click_button "Void"

      expect(page).to have_content("Purchase voided.")
      expect(page).to have_content("Cancelled")
      expect(RawMaterial.find_by(name: "Voidable Fabric").on_hand_qty).to eq(0)
    end
  end

  describe "sales sees a restricted inventory view" do
    let!(:article) { create(:article, name: "Shirt") }
    let!(:design)  { create(:design,  name: "Plain") }
    let!(:size)    { create(:size, number: 20) }

    before do
      variant = ProductVariant.find_or_create_for(article: article, design: design, size: size, color: nil)
      variant.update_columns(on_hand_qty: 30, avg_cost: 450)
    end

    it "shows finished quantities but no costs, panels, or buy actions" do
      log_in_as(sales)
      visit inventory_path

      expect(page).to have_content("Finished Goods")
      expect(page).to have_content("30")        # finished quantity visible
      expect(page).not_to have_content("Avg Cost")
      expect(page).not_to have_content("Raw Materials")
      expect(page).not_to have_button("+ Buy Fabric")
    end
  end
end
