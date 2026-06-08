# frozen_string_literal: true

require "rails_helper"

# End-to-end login + navigation flow.
#
# Uses rack_test driver — the Phase A login/nav screens are entirely
# server-rendered with no JavaScript dependency, so rack_test fully
# exercises the journey without requiring Chrome/Selenium.
RSpec.describe "Login and navigation", type: :system do
  before { driven_by(:rack_test) }

  # Nav labels as rendered by AppLayout::SidebarComponent::NAV_ITEMS
  OWNER_ONLY_NAV = [ "Dashboard", "Production", "Payments & Cash", "Reports" ].freeze
  SHARED_NAV     = [ "Sales & Invoicing", "Inventory", "Customers & Suppliers" ].freeze

  let(:owner) { create(:user, :owner, username: "owner_e2e", password: "password123") }
  let(:sales)  { create(:user, username: "sales_e2e",  password: "password123") }

  def log_in_as(username, password)
    visit new_session_path
    fill_in "username", with: username
    fill_in "password", with: password
    click_button "Sign in"
  end

  describe "owner login and full navigation" do
    before { owner } # ensure record exists before visit

    it "logs in and sees all seven nav sections, then logs out" do
      log_in_as(owner.username, "password123")

      # Redirected to dashboard after owner login
      expect(page).to have_current_path(dashboard_path)

      # All 7 nav items must be present
      (OWNER_ONLY_NAV + SHARED_NAV).each do |label|
        expect(page).to have_link(label)
      end

      # Log out via the sidebar link
      click_link "Log out"

      # Redirected back to login
      expect(page).to have_current_path(new_session_path)
    end
  end

  describe "sales login and restricted navigation" do
    before { sales } # ensure record exists before visit

    it "logs in and sees only the shared sections" do
      log_in_as(sales.username, "password123")

      # Redirected to sales after sales login
      expect(page).to have_current_path(sales_path)

      # Shared sections must be visible
      SHARED_NAV.each do |label|
        expect(page).to have_link(label)
      end

      # Owner-only sections must NOT appear in the nav
      OWNER_ONLY_NAV.each do |label|
        expect(page).not_to have_link(label)
      end
    end

    it "redirected away from an owner-only path after sales login" do
      log_in_as(sales.username, "password123")

      visit dashboard_path

      # Should be bounced — either redirected or shown an auth flash,
      # but not the Dashboard page content
      expect(page).not_to have_content("KPIs, sales chart and cash position")
    end
  end
end
