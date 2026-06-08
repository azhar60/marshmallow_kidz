require "rails_helper"

RSpec.describe AppLayout::SidebarComponent, type: :component do
  let(:owner) { build(:user, role: :owner, username: "owner_user") }
  let(:sales_user) { build(:user, role: :sales, username: "sales_user") }

  describe "rendered for an OWNER" do
    before { render_inline(described_class.new(user: owner)) }

    it "shows the Dashboard link" do
      expect(page).to have_link("Dashboard")
    end

    it "shows the Sales & Invoicing link" do
      expect(page).to have_text("Sales & Invoicing")
    end

    it "shows the Inventory link" do
      expect(page).to have_link("Inventory")
    end

    it "shows the Production link" do
      expect(page).to have_link("Production")
    end

    it "shows the Customers & Suppliers link" do
      expect(page).to have_text("Customers & Suppliers")
    end

    it "shows the Payments & Cash link" do
      expect(page).to have_text("Payments & Cash")
    end

    it "shows the Reports link" do
      expect(page).to have_link("Reports")
    end

    it "shows all 7 nav links" do
      expect(page).to have_css(".nav a", count: 7)
    end

    it "shows the owner username" do
      expect(page).to have_text("owner_user")
    end

    it "shows Management as the role label" do
      expect(page).to have_text("Management")
    end
  end

  describe "rendered for a SALES user" do
    before { render_inline(described_class.new(user: sales_user)) }

    it "shows the Sales & Invoicing link" do
      expect(page).to have_text("Sales & Invoicing")
    end

    it "shows the Inventory link" do
      expect(page).to have_link("Inventory")
    end

    it "shows the Customers & Suppliers link" do
      expect(page).to have_text("Customers & Suppliers")
    end

    it "does NOT show the Dashboard link" do
      expect(page).not_to have_link("Dashboard")
    end

    it "does NOT show the Production link" do
      expect(page).not_to have_link("Production")
    end

    it "does NOT show the Payments & Cash link" do
      expect(page).not_to have_text("Payments & Cash")
    end

    it "does NOT show the Reports link" do
      expect(page).not_to have_link("Reports")
    end

    it "shows only 3 nav links" do
      expect(page).to have_css(".nav a", count: 3)
    end

    it "shows Sales Staff as the role label" do
      expect(page).to have_text("Sales Staff")
    end
  end

  describe "active link marking" do
    it "marks the current section link as active" do
      render_inline(described_class.new(user: owner, current_section: :dashboard))
      expect(page).to have_css(".nav a.active", text: "Dashboard")
    end

    it "does not mark other links as active" do
      render_inline(described_class.new(user: owner, current_section: :dashboard))
      expect(page).not_to have_css(".nav a.active", text: "Sales & Invoicing")
    end
  end
end
