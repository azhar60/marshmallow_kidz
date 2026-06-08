# frozen_string_literal: true

require "rails_helper"

RSpec.describe DemoUsers, ".seed!" do
  it "creates an owner demo user" do
    DemoUsers.seed!

    owner = User.find_by!(username: "owner")
    expect(owner).to be_owner
    expect(owner.authenticate("password123")).to be_truthy
  end

  it "creates a sales demo user" do
    DemoUsers.seed!

    sales = User.find_by!(username: "sales")
    expect(sales).to be_sales
    expect(sales.authenticate("password123")).to be_truthy
  end

  it "is idempotent — re-running does not create duplicate users" do
    DemoUsers.seed!
    count_after_first = User.count

    expect { DemoUsers.seed! }.not_to change(User, :count)
    expect(User.count).to eq(count_after_first)
  end

  it "reconciles the role if a user already exists with a different role" do
    User.create!(username: "owner", password: "password123", role: :sales)

    DemoUsers.seed!

    expect(User.find_by!(username: "owner")).to be_owner
  end
end
