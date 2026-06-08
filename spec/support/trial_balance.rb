module TrialBalanceHelper
  # Asserts that the books are balanced as of the given date:
  # total debits across all journal lines == total credits.
  # Uses Account.trial_balance which aggregates over ALL statuses
  # (posted + reversed) to correctly reflect the double-entry invariant.
  def expect_books_balanced(as_of: Date.current)
    tb = Account.trial_balance(as_of: as_of)
    expect(tb[:debit]).to eq(tb[:credit]),
      "Trial balance is out of balance: debit=#{tb[:debit].inspect} credit=#{tb[:credit].inspect}"
  end
end

RSpec.configure do |config|
  config.include TrialBalanceHelper
end
