# frozen_string_literal: true

require "rails_helper"

RSpec.describe SizeChart, type: :model do
  describe ".seed!" do
    it "creates exactly 9 sizes with the correct numbers" do
      expect { SizeChart.seed! }.to change(Size, :count).by(9)

      expected_numbers = [ 12, 14, 16, 18, 20, 22, 24, 26, 28 ]
      expect(Size.pluck(:number).sort).to include(*expected_numbers)
    end

    it "assigns an age_range to every seeded size" do
      SizeChart.seed!

      SizeChart::SIZES.each do |attrs|
        size = Size.find_by!(number: attrs[:number])
        expect(size.age_range).to eq(attrs[:age_range])
      end
    end

    it "is idempotent — re-running does not create duplicate sizes" do
      SizeChart.seed!
      count_after_first = Size.count

      expect { SizeChart.seed! }.not_to change(Size, :count)
      expect(Size.count).to eq(count_after_first)
    end

    it "covers the full range from 0–6 Months through 13–14 Years" do
      SizeChart.seed!

      expect(Size.find_by!(number: 12).age_range).to eq("0–6 Months")
      expect(Size.find_by!(number: 28).age_range).to eq("13–14 Years")
    end
  end
end
