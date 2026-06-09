require "rails_helper"

RSpec.describe ChartOfAccounts, type: :model do
  describe ".seed!" do
    subject(:seed!) { ChartOfAccounts.seed! }

    # ---------------------------------------------------------------------------
    # Required accounts: code => { name:, account_type: }
    # ---------------------------------------------------------------------------
    REQUIRED_ACCOUNTS = {
      "1100" => { name: "Cash in Hand",                account_type: :asset },
      "1110" => { name: "Bank",                         account_type: :asset },
      "1200" => { name: "Inventory – Raw Material",     account_type: :asset },
      "1210" => { name: "Inventory – WIP",              account_type: :asset },
      "1220" => { name: "Inventory – Finished Goods",   account_type: :asset },
      "1230" => { name: "Inventory – Consumables",      account_type: :asset },
      "1300" => { name: "Accounts Receivable",          account_type: :asset },
      "2100" => { name: "Accounts Payable",             account_type: :liability },
      "3100" => { name: "Opening Balance Equity",       account_type: :equity },
      "3200" => { name: "Partner Capital",              account_type: :equity },
      "3300" => { name: "Partner Drawings",             account_type: :equity },
      "4100" => { name: "Sales",                        account_type: :income },
      "5100" => { name: "Cost of Goods Sold (COGS)",    account_type: :expense },
      "5200" => { name: "Wages",                        account_type: :expense },
      "5300" => { name: "Job-work",                     account_type: :expense },
      "5400" => { name: "Donations & Charity",          account_type: :expense }
    }.freeze

    it "creates all required accounts on first call" do
      seed!
      REQUIRED_ACCOUNTS.each do |code, attrs|
        account = Account.find_by(code: code)
        expect(account).to be_present, "Expected account with code #{code} (#{attrs[:name]}) to exist"
        expect(account.name).to eq(attrs[:name])
        expect(account.account_type.to_sym).to eq(attrs[:account_type])
      end
    end

    it "assigns correct account_types" do
      seed!
      asset_codes    = %w[1100 1110 1200 1210 1220 1230 1300]
      liability_codes = %w[2100]
      equity_codes   = %w[3100 3200 3300]
      income_codes   = %w[4100]
      expense_codes  = %w[5100 5200 5300 5400]

      asset_codes.each    { |c| expect(Account.find_by(code: c)).to be_asset,    "#{c} should be asset" }
      liability_codes.each { |c| expect(Account.find_by(code: c)).to be_liability, "#{c} should be liability" }
      equity_codes.each   { |c| expect(Account.find_by(code: c)).to be_equity,   "#{c} should be equity" }
      income_codes.each   { |c| expect(Account.find_by(code: c)).to be_income,   "#{c} should be income" }
      expense_codes.each  { |c| expect(Account.find_by(code: c)).to be_expense,  "#{c} should be expense" }
    end

    it "is idempotent — calling twice does not create duplicates" do
      seed!
      count_after_first = Account.count
      seed!
      expect(Account.count).to eq(count_after_first),
        "Expected Account.count to remain #{count_after_first} after second seed!, but got #{Account.count}"
    end

    it "has no duplicate codes after two calls" do
      seed!
      seed!
      codes = Account.pluck(:code)
      expect(codes).to eq(codes.uniq), "Duplicate codes found: #{codes.tally.select { |_, v| v > 1 }.keys}"
    end

    it "creates the Partner Capital placeholder (equity) for future per-partner expansion" do
      seed!
      account = Account.find_by(code: "3200")
      expect(account).to be_present
      expect(account.name).to eq("Partner Capital")
      expect(account).to be_equity
    end

    it "creates the Partner Drawings placeholder (equity) for future per-partner expansion" do
      seed!
      account = Account.find_by(code: "3300")
      expect(account).to be_present
      expect(account.name).to eq("Partner Drawings")
      expect(account).to be_equity
    end
  end
end
