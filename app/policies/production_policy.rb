class ProductionPolicy < ApplicationPolicy
  def index? = owner?
end
