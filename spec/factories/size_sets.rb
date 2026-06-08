FactoryBot.define do
  factory :size_set do
    sequence(:name) { |n| "Size Set #{n}" }
    active { true }
  end
end
