FactoryBot.define do
  factory :purchase_line do
    association :purchase
    association :stockable, factory: :raw_material
    quantity  { 10 }
    unit_cost { 100 }
  end
end
