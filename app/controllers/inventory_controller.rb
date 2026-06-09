class InventoryController < ApplicationController
  def index
    authorize :inventory, :index?
    @manage = policy(:inventory).manage?

    @finished_variants = ProductVariant.includes(:article, :design, :color, :size).order(:label)

    return unless @manage

    @raw_materials    = RawMaterial.active.order(:name)
    @consumables      = Consumable.order(:kind)
    @branding_cost    = Consumable.branding_cost_per_garment
    @recent_purchases = Purchase.includes(:supplier, :lines).order(created_at: :desc).limit(20)

    # Option data for the Buy / Add modal forms.
    @suppliers = Party.where.not(party_type: :customer).order(:name)
    @articles  = Article.order(:name)
    @designs   = Design.order(:name)
    @colors    = Color.order(:name)
    @sizes     = Size.order(:number)
  end
end
