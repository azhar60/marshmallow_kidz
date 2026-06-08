FactoryBot.define do
  factory :user do
    sequence(:username) { |n| "user#{n}" }
    password { "password123" }
    role { :sales }

    trait :owner do
      role { :owner }
    end
  end
end
