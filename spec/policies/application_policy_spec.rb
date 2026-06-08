require "rails_helper"

RSpec.describe ApplicationPolicy, type: :policy do
  subject(:policy) { described_class.new(user, record) }

  let(:record) { User.new }

  describe "role helpers" do
    describe "#owner?" do
      context "when user is an owner" do
        let(:user) { create(:user, :owner) }

        it "returns true" do
          expect(policy.owner?).to be true
        end
      end

      context "when user is sales" do
        let(:user) { create(:user) }

        it "returns false" do
          expect(policy.owner?).to be false
        end
      end

      context "when user is nil" do
        let(:user) { nil }

        it "returns false" do
          expect(policy.owner?).to be false
        end
      end
    end

    describe "#owner_or_sales?" do
      context "when user is an owner" do
        let(:user) { create(:user, :owner) }

        it "returns true" do
          expect(policy.owner_or_sales?).to be true
        end
      end

      context "when user is sales" do
        let(:user) { create(:user) }

        it "returns true" do
          expect(policy.owner_or_sales?).to be true
        end
      end

      context "when user is nil" do
        let(:user) { nil }

        it "returns false" do
          expect(policy.owner_or_sales?).to be false
        end
      end
    end
  end

  describe "default action predicates (deny-by-default)" do
    let(:user) { create(:user, :owner) }

    %i[index? show? create? new? update? edit? destroy?].each do |action|
      it "returns false for ##{action}" do
        expect(policy.public_send(action)).to be false
      end
    end
  end
end
