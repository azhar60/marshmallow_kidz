module Inventory
  class FinishedGoodsTableComponent < ViewComponent::Base
    SOURCE_LABELS = {
      "manufactured"        => "Manufactured",
      "purchased_own_label" => "Purchased · own label",
      "purchased_no_label"  => "Purchased · no label"
    }.freeze

    def initialize(variants:, show_costs: false)
      @variants   = variants
      @show_costs = show_costs
    end

    attr_reader :variants

    def show_costs?
      @show_costs
    end

    def column_count
      show_costs? ? 8 : 7
    end

    def source_label(variant)
      SOURCE_LABELS.fetch(variant.source_type, variant.source_type)
    end
  end
end
