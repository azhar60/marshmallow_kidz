class SalesPolicy < ApplicationPolicy
  def index? = owner_or_sales?
end
