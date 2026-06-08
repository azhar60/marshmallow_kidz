module AppLayout
  class SidebarComponent < ViewComponent::Base
    NAV_ITEMS = [
      {
        key: :dashboard,
        label: "Dashboard",
        path_helper: :dashboard_path,
        owner_only: true,
        icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/></svg>'
      },
      {
        key: :sales,
        label: "Sales & Invoicing",
        path_helper: :sales_path,
        owner_only: false,
        icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="9" cy="21" r="1"/><circle cx="20" cy="21" r="1"/><path d="M1 1h4l2.6 13.4a2 2 0 0 0 2 1.6h9.7a2 2 0 0 0 2-1.6L23 6H6"/></svg>'
      },
      {
        key: :inventory,
        label: "Inventory",
        path_helper: :inventory_path,
        owner_only: false,
        icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M21 16V8a2 2 0 0 0-1-1.7l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.7l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16z"/><path d="M3.3 7 12 12l8.7-5M12 22V12"/></svg>'
      },
      {
        key: :production,
        label: "Production",
        path_helper: :production_path,
        owner_only: true,
        icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="6" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><path d="M20 4 8.1 15.9M14.5 12.5 20 20M8.1 8.1 12 12"/></svg>'
      },
      {
        key: :parties,
        label: "Customers & Suppliers",
        path_helper: :parties_path,
        owner_only: false,
        icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 0 0-3-3.9M16 3.1a4 4 0 0 1 0 7.8"/></svg>'
      },
      {
        key: :payments,
        label: "Payments & Cash",
        path_helper: :payments_path,
        owner_only: true,
        icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M21 12V7H5a2 2 0 0 1 0-4h14v4"/><path d="M3 5v14a2 2 0 0 0 2 2h16v-5"/><path d="M18 12a2 2 0 0 0 0 4h4v-4z"/></svg>'
      },
      {
        key: :reports,
        label: "Reports",
        path_helper: :reports_path,
        owner_only: true,
        icon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M3 3v18h18"/><path d="M7 14l3-4 3 2 4-6"/></svg>'
      }
    ].freeze

    def initialize(user:, current_section: nil)
      @user = user
      @current_section = current_section
    end

    def visible_nav_items
      NAV_ITEMS.select { |item| visible?(item) }
    end

    def active?(item)
      item[:key] == @current_section
    end

    def user_initials
      @user.username.first(2).upcase
    end

    def user_role_label
      @user.owner? ? "Management" : "Sales Staff"
    end

    private

    def visible?(item)
      return true unless item[:owner_only]

      @user.owner?
    end
  end
end
