FactoryBot.define do
  factory :stock_movement do
    association :stockable, factory: :product_variant
    stage     { :finished }
    quantity  { 10 }
    unit_cost { 100 }
    source    { nil }
  end
end
