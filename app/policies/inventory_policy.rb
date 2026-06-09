class InventoryPolicy < ApplicationPolicy
  # Both roles can view the inventory screen (sales sees finished-goods only).
  def index? = owner_or_sales?

  # Owner-only: seeing avg-cost figures, the raw-material & consumable panels,
  # and the Buy / Add / Void actions. Sales is limited to finished quantities.
  def manage? = owner?
end
