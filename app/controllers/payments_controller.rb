class PaymentsController < ApplicationController
  def index
    authorize :payments, :index?
  end
end
