class SalesController < ApplicationController
  def index
    authorize :sales, :index?
  end
end
