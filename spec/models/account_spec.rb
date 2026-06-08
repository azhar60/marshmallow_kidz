require "rails_helper"

RSpec.describe Account, type: :model do
  subject(:account) { build(:account) }

  describe "associations" do
    it { is_expected.to have_many(:journal_lines) }
  end

  describe "#balance" do
    let(:cash_account)    { create(:account, :asset,   code: "1000-BAL") }
    let(:revenue_account) { create(:account, :income,  code: "4000-BAL") }
    let(:amount)          { BigDecimal("500.00") }

    context "after posting a balanced entry" do
      before do
        JournalEntry.post!(
          entry_date: Date.current,
          lines: [
            { account: cash_account,    debit: amount, credit: 0 },
            { account: revenue_account, debit: 0,      credit: amount }
          ]
        )
      end

      it "returns a positive balance for the debit (asset) account" do
        expect(cash_account.balance).to eq(amount)
      end

      it "returns a negative balance for the credit (income) account" do
        expect(revenue_account.balance).to eq(-amount)
      end
    end

    context "after posting then reversing an entry" do
      before do
        entry = JournalEntry.post!(
          entry_date: Date.current,
          lines: [
            { account: cash_account,    debit: amount, credit: 0 },
            { account: revenue_account, debit: 0,      credit: amount }
          ]
        )
        entry.reverse!
      end

      it "returns 0 for the debit account — reversal cancels the original" do
        expect(cash_account.balance).to eq(BigDecimal("0"))
      end

      it "returns 0 for the credit account — reversal cancels the original" do
        expect(revenue_account.balance).to eq(BigDecimal("0"))
      end
    end

    context "as_of date cutoff" do
      let(:past_date)   { 10.days.ago.to_date }
      let(:future_date) { 10.days.from_now.to_date }

      before do
        JournalEntry.post!(
          entry_date: future_date,
          lines: [
            { account: cash_account,    debit: amount, credit: 0 },
            { account: revenue_account, debit: 0,      credit: amount }
          ]
        )
      end

      it "excludes entries dated after as_of" do
        expect(cash_account.balance(as_of: past_date)).to eq(BigDecimal("0"))
      end

      it "includes entries dated on or before as_of" do
        expect(cash_account.balance(as_of: future_date)).to eq(amount)
      end
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:code) }

    describe "code uniqueness (case-sensitive)" do
      it "rejects a duplicate code" do
        create(:account, code: "CASH")
        dup = build(:account, code: "CASH")
        expect(dup).not_to be_valid
        expect(dup.errors[:code]).to be_present
      end

      it "allows a code that differs only in case" do
        create(:account, code: "CASH")
        expect(build(:account, code: "cash")).to be_valid
      end
    end
  end

  describe "account_type enum" do
    it do
      is_expected.to define_enum_for(:account_type)
        .with_values(asset: 0, liability: 1, equity: 2, income: 3, expense: 4)
        .backed_by_column_of_type(:integer)
    end

    it "exposes per-type scopes" do
      asset   = create(:account, :asset,     code: "1000")
      expense = create(:account, :expense,   code: "5000")

      expect(Account.asset).to include(asset)
      expect(Account.asset).not_to include(expense)
      expect(Account.expense).to include(expense)
    end

    it "exposes per-type predicates" do
      expect(build(:account, :asset)).to be_asset
      expect(build(:account, :liability)).to be_liability
      expect(build(:account, :equity)).to be_equity
      expect(build(:account, :income)).to be_income
      expect(build(:account, :expense)).to be_expense
    end
  end

  describe "active flag" do
    it "defaults to true" do
      account = Account.new
      expect(account.active).to be true
    end

    it "can be set to false" do
      account = build(:account, active: false)
      expect(account).not_to be_active
    end
  end

  describe "active scope" do
    it "returns only active accounts" do
      active_account   = create(:account, code: "A100", active: true)
      inactive_account = create(:account, code: "A101", active: false)

      expect(Account.active).to include(active_account)
      expect(Account.active).not_to include(inactive_account)
    end
  end
end
