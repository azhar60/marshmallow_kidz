FactoryBot.define do
  factory :article do
    sequence(:name) { |n| "Article #{n}" }
    active { true }

    trait :inactive do
      active { false }
    end
  end
end
