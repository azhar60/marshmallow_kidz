class PurchasesController < ApplicationController
  # Domain errors from Purchase.record! become user-facing flash messages
  # rather than 500s (the form normally prevents these client-side).
  rescue_from Purchase::InsufficientConsumablesError, ActiveRecord::RecordInvalid, with: :purchase_failed

  def create
    authorize Purchase
    record_purchase
    redirect_to inventory_path, notice: "Purchase recorded."
  end

  private

  def record_purchase
    case purchase_params[:purchase_type]
    when "raw_material"   then record_raw_material
    when "consumable"     then record_consumable
    when "finished_goods" then record_finished_goods
    end
  end

  def record_raw_material
    p = purchase_params
    Purchase.record!(
      **base_attrs,
      purchase_type: :raw_material,
      raw_material:  { name: p[:raw_material_name], unit: p[:raw_material_unit] },
      quantity:      p[:quantity],
      unit_cost:     p[:unit_cost]
    )
  end

  def record_consumable
    items = values_of(purchase_params[:items]).map do |item|
      { kind: item[:kind], quantity: item[:quantity], total_cost: item[:total_cost] }
    end
    Purchase.record!(**base_attrs, purchase_type: :consumable, items: items)
  end

  def record_finished_goods
    p = purchase_params
    colors = values_of(p[:colors]).map do |group|
      {
        color: group[:color_id].present? ? Color.find(group[:color_id]) : nil,
        lines: values_of(group[:lines]).map { |l| { size: Size.find(l[:size_id]), quantity: l[:quantity] } }
      }
    end
    Purchase.record!(
      **base_attrs,
      purchase_type:   :finished_goods,
      finished_source: p[:finished_source],
      article:         Article.find(p[:article_id]),
      design:          Design.find(p[:design_id]),
      price:           p[:price],
      photo:           p[:photo],
      colors:          colors
    )
  end

  def base_attrs
    p = purchase_params
    {
      supplier:      Party.find(p[:supplier_id]),
      purchase_date: p[:purchase_date],
      paid_cash:     p[:paid_cash].presence || 0,
      paid_bank:     p[:paid_bank].presence || 0,
      notes:         p[:notes]
    }
  end

  def purchase_params
    params.require(:purchase)
  end

  # Nested collections arrive as an Array (request specs / JSON) or as an
  # index-keyed Hash (HTML form fields like purchase[colors][0][...]). Return a
  # plain list of values either way.
  def values_of(param)
    return [] if param.blank?

    param.respond_to?(:values) ? param.values : param
  end

  def purchase_failed(error)
    redirect_to inventory_path, alert: "Could not record purchase: #{error.message}"
  end
end
