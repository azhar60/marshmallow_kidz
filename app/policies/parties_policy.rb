class PartiesPolicy < ApplicationPolicy
  def index? = owner_or_sales?
end
