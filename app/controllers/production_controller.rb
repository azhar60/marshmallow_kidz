class ProductionController < ApplicationController
  def index
    authorize :production, :index?
  end
end
