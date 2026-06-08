class HomeController < ApplicationController
  skip_after_action :verify_authorized

  def index
    if Current.user.owner?
      redirect_to dashboard_path
    else
      redirect_to sales_path
    end
  end
end
