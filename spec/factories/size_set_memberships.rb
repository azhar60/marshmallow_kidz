FactoryBot.define do
  factory :size_set_membership do
    association :size_set
    association :size
  end
end
