module SignInHelper
  # Sign in a user via the session endpoint (cookie-based auth).
  # Posts credentials and follows the redirect, leaving the signed cookie set.
  def sign_in(user, password: "password123")
    post session_path, params: { username: user.username, password: password }
    # The session_id signed cookie is now set for subsequent requests.
  end
end

RSpec.configure do |config|
  config.include SignInHelper, type: :request
end
