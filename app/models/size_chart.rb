# SizeChart is a data seeder module — not an ActiveRecord model.
#
# It defines the standard Marshmallow Kidz kids garment sizes and exposes
# a single idempotent class method, `seed!`, which can be called repeatedly
# without creating duplicate records.
#
# The nine even sizes (12–28) correspond to the size grid shown in the
# client mockup (Task 7 / spec §6).
#
# NOTE: Exact body measurements (length, chest, sleeve, neck) are
# client-supplied setup data (spec §7 Assumptions) and were not provided
# during development. The placeholder values below are reasonable estimates
# for South-Asian/Egyptian children's RTW garments and should be replaced
# with the client's official measurement chart during production setup.
module SizeChart
  SIZES = [
    { number: 12, age_range: "0–6 Months",   length: 47.0, chest: 46.0, sleeve: 16.0, neck: 22.0 },
    { number: 14, age_range: "6–12 Months",  length: 52.0, chest: 48.0, sleeve: 18.0, neck: 23.0 },
    { number: 16, age_range: "1–2 Years",    length: 57.0, chest: 51.0, sleeve: 21.0, neck: 24.0 },
    { number: 18, age_range: "2–3 Years",    length: 62.0, chest: 54.0, sleeve: 24.0, neck: 25.0 },
    { number: 20, age_range: "3–5 Years",    length: 67.0, chest: 57.0, sleeve: 27.0, neck: 26.0 },
    { number: 22, age_range: "5–7 Years",    length: 72.0, chest: 60.0, sleeve: 30.0, neck: 27.0 },
    { number: 24, age_range: "7–9 Years",    length: 78.0, chest: 64.0, sleeve: 34.0, neck: 28.0 },
    { number: 26, age_range: "9–11 Years",   length: 84.0, chest: 68.0, sleeve: 38.0, neck: 29.0 },
    { number: 28, age_range: "13–14 Years",  length: 90.0, chest: 72.0, sleeve: 42.0, neck: 30.0 }
  ].freeze

  # Idempotently creates (or finds existing) standard sizes.
  # Keyed on `number` (unique DB index), so re-running is safe in all environments.
  def self.seed!
    SIZES.each do |attrs|
      Size.find_or_create_by!(number: attrs[:number]) do |size|
        size.age_range = attrs[:age_range]
        size.length    = attrs[:length]
        size.chest     = attrs[:chest]
        size.sleeve    = attrs[:sleeve]
        size.neck      = attrs[:neck]
      end
    end
  end
end
