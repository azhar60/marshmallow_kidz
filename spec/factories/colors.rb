FactoryBot.define do
  factory :color do
    sequence(:name) { |n| "Color #{n}" }
    active { true }

    trait :inactive do
      active { false }
    end
  end
end
