FactoryBot.define do
  factory :size do
    sequence(:number) { |n| 12 + (n - 1) * 2 }  # 12, 14, 16, 18, ...
    age_range { nil }
    length    { nil }
    chest     { nil }
    sleeve    { nil }
    neck      { nil }
    active    { true }
  end
end
