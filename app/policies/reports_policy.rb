class ReportsPolicy < ApplicationPolicy
  def index? = owner?
end
