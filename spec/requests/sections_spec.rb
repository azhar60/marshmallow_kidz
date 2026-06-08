require "rails_helper"

RSpec.describe "Section access control", type: :request do
  let(:owner) { create(:user, :owner, password: "password123") }
  let(:sales_user) { create(:user, role: :sales, password: "password123") }

  # Sections and their expected access
  OWNER_ONLY_SECTIONS = %i[dashboard production payments reports].freeze
  SHARED_SECTIONS     = %i[sales parties inventory].freeze

  describe "OWNER can access all seven sections" do
    before { sign_in(owner) }

    (OWNER_ONLY_SECTIONS + SHARED_SECTIONS).each do |section|
      it "GET /#{section} returns 200" do
        get send(:"#{section}_path")
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "SALES user can access only sales/parties/inventory" do
    before { sign_in(sales_user) }

    SHARED_SECTIONS.each do |section|
      it "GET /#{section} returns 200" do
        get send(:"#{section}_path")
        expect(response).to have_http_status(:ok)
      end
    end

    OWNER_ONLY_SECTIONS.each do |section|
      it "GET /#{section} redirects (Pundit::NotAuthorizedError)" do
        get send(:"#{section}_path")
        expect(response).to have_http_status(:redirect)
      end
    end
  end

  describe "Unauthenticated user is redirected to login" do
    it "GET /dashboard redirects to login" do
      get dashboard_path
      expect(response).to redirect_to(new_session_path)
    end
  end
end
