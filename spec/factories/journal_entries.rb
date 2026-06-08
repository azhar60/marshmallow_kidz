FactoryBot.define do
  factory :journal_entry do
    entry_date { Date.current }
    memo       { "Test journal entry" }
    status     { :posted }

    # Transient attributes for building balanced entries
    transient do
      debit_account  { nil }
      credit_account { nil }
      amount         { "100.00" }
    end

    trait :balanced do
      after(:build) do |entry, evaluator|
        debit_acc  = evaluator.debit_account  || build(:account)
        credit_acc = evaluator.credit_account || build(:account)
        amt        = evaluator.amount

        entry.lines.build(account: debit_acc,  debit: amt, credit: "0.00")
        entry.lines.build(account: credit_acc, debit: "0.00", credit: amt)
      end
    end
  end
end
