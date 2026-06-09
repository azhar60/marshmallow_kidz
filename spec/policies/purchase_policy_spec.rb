# frozen_string_literal: true

require "rails_helper"

RSpec.describe PurchasePolicy, type: :policy do
  subject(:policy) { described_class.new(user, Purchase) }

  context "when user is an owner" do
    let(:user) { create(:user, :owner) }

    it { expect(policy.create?).to be true }
    it { expect(policy.new?).to be true }
    it { expect(policy.void?).to be true }
  end

  context "when user is sales" do
    let(:user) { create(:user) }

    it { expect(policy.create?).to be false }
    it { expect(policy.new?).to be false }
    it { expect(policy.void?).to be false }
  end

  context "when user is unauthenticated" do
    let(:user) { nil }

    it { expect(policy.create?).to be false }
    it { expect(policy.void?).to be false }
  end
end
