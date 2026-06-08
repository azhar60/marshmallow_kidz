FactoryBot.define do
  factory :account do
    sequence(:name) { |n| "Account #{n}" }
    sequence(:code) { |n| format("%04d", n) }
    account_type { :asset }
    active { true }

    trait :asset do
      account_type { :asset }
    end

    trait :liability do
      account_type { :liability }
    end

    trait :equity do
      account_type { :equity }
    end

    trait :income do
      account_type { :income }
    end

    trait :expense do
      account_type { :expense }
    end

    trait :inactive do
      active { false }
    end
  end
end
