FactoryBot.define do
  factory :journal_line do
    association :journal_entry
    association :account
    debit  { "100.00" }
    credit { "0.00" }

    trait :credit_line do
      debit  { "0.00" }
      credit { "100.00" }
    end
  end
end
