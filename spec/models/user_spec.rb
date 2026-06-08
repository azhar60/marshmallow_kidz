require "rails_helper"

RSpec.describe User, type: :model do
  subject(:user) { build(:user) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:username) }
    it { is_expected.to validate_uniqueness_of(:username).case_insensitive }
    it { is_expected.to have_secure_password }
  end

  describe "role enum" do
    it { is_expected.to define_enum_for(:role).with_values(sales: 0, owner: 1).backed_by_column_of_type(:integer) }

    it "defaults to sales" do
      expect(user.role).to eq("sales")
    end

    it "has owner? predicate" do
      user.role = :owner
      expect(user).to be_owner
    end

    it "has sales? predicate" do
      expect(user).to be_sales
    end
  end

  describe "username normalization" do
    it "strips and downcases username" do
      user.username = "  Alice  "
      user.valid?
      expect(user.username).to eq("alice")
    end
  end
end
