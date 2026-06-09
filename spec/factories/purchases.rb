FactoryBot.define do
  factory :purchase do
    association :supplier, factory: %i[party material_supplier]
    purchase_date { Date.current }
    purchase_type { :raw_material }
    paid_cash { 0 }
    paid_bank { 0 }

    trait :consumable do
      purchase_type { :consumable }
    end

    trait :finished_goods do
      association :supplier, factory: %i[party fg_supplier]
      purchase_type   { :finished_goods }
      finished_source { :own_label }
    end
  end
end
