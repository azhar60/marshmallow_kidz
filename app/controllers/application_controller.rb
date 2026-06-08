class ApplicationController < ActionController::Base
  include Authentication
  include Pundit::Authorization

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  after_action :verify_authorized

  rescue_from Pundit::NotAuthorizedError, with: :pundit_not_authorized

  private

  # Pundit user — this app uses Current.user (set by the Authentication concern)
  def pundit_user
    Current.user
  end

  def pundit_not_authorized
    redirect_back fallback_location: root_path, alert: "You are not authorized to do that."
  end
end
