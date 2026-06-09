require "rails_helper"

RSpec.describe Consumables, type: :model do
  describe ".seed!" do
    it "creates the three consumable kinds" do
      Consumables.seed!
      expect(Consumable.pluck(:kind)).to match_array(%w[card label tag])
    end

    it "is idempotent" do
      Consumables.seed!
      expect { Consumables.seed! }.not_to change(Consumable, :count)
    end
  end
end
