require "rails_helper"

RSpec.describe "Account.trial_balance", type: :model do
  let(:cash_account)    { create(:account, :asset,   code: "TB-1000") }
  let(:revenue_account) { create(:account, :income,  code: "TB-4000") }
  let(:expense_account) { create(:account, :expense, code: "TB-5000") }
  let(:amount)          { BigDecimal("300.00") }

  describe "return structure" do
    it "returns a Hash with :debit and :credit keys" do
      result = Account.trial_balance
      expect(result).to include(:debit, :credit)
    end

    it "returns BigDecimal values" do
      JournalEntry.post!(
        entry_date: Date.current,
        lines: [
          { account: cash_account,    debit: amount, credit: 0 },
          { account: revenue_account, debit: 0,      credit: amount }
        ]
      )
      result = Account.trial_balance
      expect(result[:debit]).to  be_a(BigDecimal)
      expect(result[:credit]).to be_a(BigDecimal)
    end
  end

  describe "balance invariant after post!" do
    it "debits equal credits after a single balanced posting" do
      JournalEntry.post!(
        entry_date: Date.current,
        lines: [
          { account: cash_account,    debit: amount, credit: 0 },
          { account: revenue_account, debit: 0,      credit: amount }
        ]
      )
      expect_books_balanced
    end

    it "debits equal credits after multiple balanced postings" do
      JournalEntry.post!(
        entry_date: Date.current,
        lines: [
          { account: cash_account,    debit: "100.00", credit: 0 },
          { account: revenue_account, debit: 0,        credit: "100.00" }
        ]
      )
      JournalEntry.post!(
        entry_date: Date.current,
        lines: [
          { account: cash_account,    debit: 0,        credit: "50.00" },
          { account: expense_account, debit: "50.00",  credit: 0 }
        ]
      )
      expect_books_balanced
    end
  end

  describe "balance invariant after reverse!" do
    it "debits equal credits after posting then reversing" do
      entry = JournalEntry.post!(
        entry_date: Date.current,
        lines: [
          { account: cash_account,    debit: amount, credit: 0 },
          { account: revenue_account, debit: 0,      credit: amount }
        ]
      )
      entry.reverse!
      expect_books_balanced
    end

    it "total debits and credits are both doubled after reversal (original + mirror)" do
      entry = JournalEntry.post!(
        entry_date: Date.current,
        lines: [
          { account: cash_account,    debit: amount, credit: 0 },
          { account: revenue_account, debit: 0,      credit: amount }
        ]
      )
      entry.reverse!
      tb = Account.trial_balance
      # Original: Dr Cash 300 / Cr Revenue 300
      # Reversal: Dr Revenue 300 / Cr Cash 300
      # All lines count → total debit = 600, total credit = 600
      expect(tb[:debit]).to  eq(BigDecimal("600.00"))
      expect(tb[:credit]).to eq(BigDecimal("600.00"))
    end
  end

  describe "as_of date cutoff" do
    let(:past_date)   { 10.days.ago.to_date }
    let(:future_date) { 10.days.from_now.to_date }

    it "excludes entries after the as_of date" do
      JournalEntry.post!(
        entry_date: future_date,
        lines: [
          { account: cash_account,    debit: amount, credit: 0 },
          { account: revenue_account, debit: 0,      credit: amount }
        ]
      )
      tb = Account.trial_balance(as_of: past_date)
      expect(tb[:debit]).to  eq(BigDecimal("0"))
      expect(tb[:credit]).to eq(BigDecimal("0"))
    end

    it "remains balanced when filtered by as_of" do
      JournalEntry.post!(
        entry_date: Date.current,
        lines: [
          { account: cash_account,    debit: amount, credit: 0 },
          { account: revenue_account, debit: 0,      credit: amount }
        ]
      )
      expect_books_balanced(as_of: Date.current)
    end
  end
end
