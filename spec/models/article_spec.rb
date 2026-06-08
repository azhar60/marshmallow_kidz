require "rails_helper"

RSpec.describe Article, type: :model do
  subject(:article) { build(:article) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name) }

    it "treats name as case-sensitive (a different-cased name is allowed)" do
      create(:article, name: "Shirt")
      expect(build(:article, name: "shirt")).to be_valid
    end

    it "rejects an exact duplicate name" do
      create(:article, name: "Shirt")
      expect(build(:article, name: "Shirt")).not_to be_valid
    end
  end

  describe "active flag" do
    it "defaults to true" do
      expect(Article.new.active).to be true
    end

    it "can be set to false" do
      expect(build(:article, active: false)).not_to be_active
    end
  end

  describe "active scope" do
    it "returns only active articles" do
      active_record   = create(:article)
      inactive_record = create(:article, :inactive)
      expect(Article.active).to include(active_record)
      expect(Article.active).not_to include(inactive_record)
    end
  end
end
