FactoryBot.define do
  factory :product_variant do
    association :article
    association :design
    association :size
    color { nil }
    sale_price { 99.99 }
    source_type { :manufactured }

    trait :with_color do
      association :color
    end

    trait :purchased_own_label do
      source_type { :purchased_own_label }
    end

    trait :purchased_no_label do
      source_type { :purchased_no_label }
    end
  end
end
