require "rails_helper"

RSpec.describe SizeSet, type: :model do
  subject(:size_set) { build(:size_set) }

  describe "associations" do
    it { is_expected.to have_many(:size_set_memberships).dependent(:destroy) }
    it { is_expected.to have_many(:sizes).through(:size_set_memberships) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name) }
  end

  describe "defaults" do
    it "defaults active to true" do
      expect(SizeSet.new.active).to be true
    end
  end

  describe "active scope" do
    it "returns only active size sets" do
      active_set   = create(:size_set, name: "Kids 12-20", active: true)
      inactive_set = create(:size_set, name: "Old Range", active: false)

      expect(SizeSet.active).to include(active_set)
      expect(SizeSet.active).not_to include(inactive_set)
    end
  end

  describe "#piece_count" do
    it "returns the number of member sizes" do
      size_set = create(:size_set, name: "Test Range")
      s1 = create(:size, number: 12)
      s2 = create(:size, number: 14)
      s3 = create(:size, number: 16)
      size_set.sizes << s1 << s2 << s3

      expect(size_set.piece_count).to eq(3)
    end

    it "returns 0 for an empty size set" do
      size_set = create(:size_set, name: "Empty Set")
      expect(size_set.piece_count).to eq(0)
    end
  end

  describe "membership wiring" do
    it "links sizes through size_set_memberships" do
      size_set = create(:size_set, name: "Linked Set")
      s1 = create(:size, number: 18)
      s2 = create(:size, number: 20)
      size_set.sizes << s1 << s2

      expect(size_set.size_set_memberships.count).to eq(2)
      expect(size_set.sizes).to include(s1, s2)
    end
  end
end
