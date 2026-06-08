class PaymentsPolicy < ApplicationPolicy
  def index? = owner?
end
