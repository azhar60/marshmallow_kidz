# frozen_string_literal: true

require "rails_helper"

RSpec.describe InventoryPolicy, type: :policy do
  subject(:policy) { described_class.new(user, :inventory) }

  describe "#index?" do
    context "when user is an owner" do
      let(:user) { create(:user, :owner) }

      it "permits access" do
        expect(policy.index?).to be true
      end
    end

    context "when user is sales" do
      let(:user) { create(:user) }

      it "permits access" do
        expect(policy.index?).to be true
      end
    end

    context "when user is nil (unauthenticated)" do
      let(:user) { nil }

      it "denies access" do
        expect(policy.index?).to be false
      end
    end
  end

  describe "#manage? (owner-only: costs, raw/consumable panels, buy/add/void)" do
    it "is true for an owner" do
      expect(described_class.new(create(:user, :owner), :inventory).manage?).to be true
    end

    it "is false for sales" do
      expect(described_class.new(create(:user), :inventory).manage?).to be false
    end

    it "is false when unauthenticated" do
      expect(described_class.new(nil, :inventory).manage?).to be false
    end
  end

  describe "non-index actions (deny-by-default)" do
    let(:user) { create(:user, :owner) }

    %i[create? edit? update? destroy?].each do |action|
      it "returns false for ##{action}" do
        expect(policy.public_send(action)).to be false
      end
    end

    context "with sales user" do
      let(:user) { create(:user) }

      %i[create? edit? update? destroy?].each do |action|
        it "returns false for ##{action}" do
          expect(policy.public_send(action)).to be false
        end
      end
    end
  end
end
