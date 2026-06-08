require "rails_helper"

RSpec.describe Size, type: :model do
  subject(:size) { build(:size) }

  describe "associations" do
    it { is_expected.to have_many(:size_set_memberships) }
    it { is_expected.to have_many(:size_sets).through(:size_set_memberships) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:number) }
    it { is_expected.to validate_uniqueness_of(:number) }
    it { is_expected.to validate_numericality_of(:number).only_integer }
  end

  describe "defaults" do
    it "defaults active to true" do
      expect(Size.new.active).to be true
    end
  end

  describe "active scope" do
    it "returns only active sizes" do
      active_size   = create(:size, number: 12, active: true)
      inactive_size = create(:size, number: 14, active: false)

      expect(Size.active).to include(active_size)
      expect(Size.active).not_to include(inactive_size)
    end
  end

  describe "decimal measurement columns" do
    it "stores length, chest, sleeve, neck as decimals" do
      size = create(:size, number: 16, length: "45.50", chest: "32.00", sleeve: "14.25", neck: "12.00")
      size.reload
      expect(size.length).to eq(BigDecimal("45.50"))
      expect(size.chest).to  eq(BigDecimal("32.00"))
      expect(size.sleeve).to eq(BigDecimal("14.25"))
      expect(size.neck).to   eq(BigDecimal("12.00"))
    end

    it "allows nil measurements" do
      size = build(:size, length: nil, chest: nil, sleeve: nil, neck: nil)
      expect(size).to be_valid
    end
  end
end
