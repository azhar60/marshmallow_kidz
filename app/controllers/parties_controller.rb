class PartiesController < ApplicationController
  def index
    authorize :parties, :index?
  end
end
