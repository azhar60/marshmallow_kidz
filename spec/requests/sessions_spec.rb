require "rails_helper"

RSpec.describe "Sessions", type: :request do
  let(:user) { create(:user, username: "testuser", password: "password123", role: :sales) }

  describe "POST /session (login)" do
    it "establishes a session with valid credentials and redirects" do
      post session_path, params: { username: user.username, password: "password123" }

      expect(response).to redirect_to(root_url)
      expect(cookies[:session_id]).to be_present
    end

    it "redirects back to login with invalid password" do
      post session_path, params: { username: user.username, password: "wrongpassword" }

      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "DELETE /session (logout)" do
    before do
      post session_path, params: { username: user.username, password: "password123" }
    end

    it "clears the session and redirects to login" do
      delete session_path

      expect(response).to redirect_to(new_session_path)
    end
  end
end
