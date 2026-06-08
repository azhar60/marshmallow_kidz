class ReportsController < ApplicationController
  def index
    authorize :reports, :index?
  end
end
