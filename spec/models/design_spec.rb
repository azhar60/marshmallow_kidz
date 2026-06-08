require "rails_helper"

RSpec.describe Design, type: :model do
  subject(:design) { build(:design) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name) }

    it "treats name as case-sensitive (a different-cased name is allowed)" do
      create(:design, name: "Plain")
      expect(build(:design, name: "plain")).to be_valid
    end

    it "rejects an exact duplicate name" do
      create(:design, name: "Plain")
      expect(build(:design, name: "Plain")).not_to be_valid
    end
  end

  describe "active flag" do
    it "defaults to true" do
      expect(Design.new.active).to be true
    end

    it "can be set to false" do
      expect(build(:design, active: false)).not_to be_active
    end
  end

  describe "active scope" do
    it "returns only active designs" do
      active_record   = create(:design)
      inactive_record = create(:design, :inactive)
      expect(Design.active).to include(active_record)
      expect(Design.active).not_to include(inactive_record)
    end
  end
end
