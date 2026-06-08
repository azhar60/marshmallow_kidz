require "rails_helper"

RSpec.describe Color, type: :model do
  subject(:color) { build(:color) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name) }

    it "treats name as case-sensitive (a different-cased name is allowed)" do
      create(:color, name: "White")
      expect(build(:color, name: "white")).to be_valid
    end

    it "rejects an exact duplicate name" do
      create(:color, name: "White")
      expect(build(:color, name: "White")).not_to be_valid
    end
  end

  describe "active flag" do
    it "defaults to true" do
      expect(Color.new.active).to be true
    end

    it "can be set to false" do
      expect(build(:color, active: false)).not_to be_active
    end
  end

  describe "active scope" do
    it "returns only active colors" do
      active_record   = create(:color)
      inactive_record = create(:color, :inactive)
      expect(Color.active).to include(active_record)
      expect(Color.active).not_to include(inactive_record)
    end
  end
end
