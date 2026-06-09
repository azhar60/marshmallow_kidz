module Inventory
  class RawMaterialsPanelComponent < ViewComponent::Base
    def initialize(materials:)
      @materials = materials
    end

    attr_reader :materials
  end
end
