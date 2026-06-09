FactoryBot.define do
  factory :raw_material do
    sequence(:name) { |n| "Material #{n}" }
    unit { :yard }
  end
end
