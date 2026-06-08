class InventoryController < ApplicationController
  def index
    authorize :inventory, :index?
  end
end
