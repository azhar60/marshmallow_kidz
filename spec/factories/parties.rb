FactoryBot.define do
  factory :party do
    sequence(:name) { |n| "Party #{n}" }
    party_type    { :customer }
    customer_kind { :wholesale }
    phone         { nil }
    address       { nil }
    opening_balance { 0 }
    active        { true }

    trait :customer do
      party_type    { :customer }
      customer_kind { :wholesale }
    end

    trait :material_supplier do
      party_type    { :material_supplier }
      customer_kind { nil }
    end

    trait :jobwork_supplier do
      party_type    { :jobwork_supplier }
      customer_kind { nil }
    end

    trait :fg_supplier do
      party_type    { :fg_supplier }
      customer_kind { nil }
    end
  end
end
