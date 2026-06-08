class InventoryPolicy < ApplicationPolicy
  def index? = owner_or_sales?
end
