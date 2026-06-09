class PurchaseCancellationsController < ApplicationController
  # Voiding a purchase is modelled as creating its cancellation (state-as-CRUD).
  def create
    @purchase = Purchase.find(params[:purchase_id])
    authorize @purchase, :void?
    @purchase.void!
    redirect_to inventory_path, notice: "Purchase voided."
  end
end
