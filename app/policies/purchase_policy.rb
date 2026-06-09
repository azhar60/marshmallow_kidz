class PurchasePolicy < ApplicationPolicy
  # Recording purchases and voiding them is owner-only; sales staff cannot
  # create or reverse money/stock transactions.
  def create? = owner?
  def new?    = owner?
  def void?   = owner?
end
