FactoryBot.define do
  factory :design do
    sequence(:name) { |n| "Design #{n}" }
    active { true }

    trait :inactive do
      active { false }
    end
  end
end
