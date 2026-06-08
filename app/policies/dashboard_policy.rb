class DashboardPolicy < ApplicationPolicy
  def index? = owner?
end
