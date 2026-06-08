require "rails_helper"

RSpec.describe SizeSetMembership, type: :model do
  subject(:membership) { build(:size_set_membership) }

  describe "associations" do
    it { is_expected.to belong_to(:size_set) }
    it { is_expected.to belong_to(:size) }
  end

  describe "validations — composite uniqueness" do
    it "rejects a duplicate size within the same size_set" do
      size_set = create(:size_set, name: "Duplicate Test Set")
      size     = create(:size, number: 22)
      create(:size_set_membership, size_set: size_set, size: size)

      dup = build(:size_set_membership, size_set: size_set, size: size)
      expect(dup).not_to be_valid
      expect(dup.errors[:size_id]).to be_present
    end

    it "allows the same size in different size_sets" do
      s1 = create(:size_set, name: "Set Alpha")
      s2 = create(:size_set, name: "Set Beta")
      size = create(:size, number: 24)
      create(:size_set_membership, size_set: s1, size: size)

      m2 = build(:size_set_membership, size_set: s2, size: size)
      expect(m2).to be_valid
    end
  end
end
