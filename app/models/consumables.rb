# Consumables is a data seeder module (not an ActiveRecord model), mirroring
# ChartOfAccounts. It idempotently creates the three branding consumable stock
# items — Cards, Labels, Tags — so they exist in every environment.
module Consumables
  def self.seed!
    Consumable.kinds.each_key do |kind|
      Consumable.find_or_create_by!(kind: kind)
    end
  end
end
