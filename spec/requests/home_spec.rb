require "rails_helper"

RSpec.describe "HomeController", type: :request do
  let(:owner) { create(:user, :owner, password: "password123") }
  let(:sales_user) { create(:user, role: :sales, password: "password123") }

  describe "GET / (root)" do
    context "when unauthenticated" do
      it "redirects to the login page" do
        get root_path
        expect(response).to redirect_to(new_session_path)
      end
    end

    context "when authenticated as owner" do
      before { sign_in(owner) }

      it "redirects to dashboard" do
        get root_path
        expect(response).to redirect_to(dashboard_path)
      end
    end

    context "when authenticated as sales user" do
      before { sign_in(sales_user) }

      it "redirects to sales" do
        get root_path
        expect(response).to redirect_to(sales_path)
      end
    end
  end
end
