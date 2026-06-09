module Inventory
  class ConsumablesPanelComponent < ViewComponent::Base
    def initialize(consumables:, branding_cost:)
      @consumables   = consumables
      @branding_cost = branding_cost
    end

    attr_reader :consumables, :branding_cost
  end
end
