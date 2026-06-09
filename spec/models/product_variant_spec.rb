require "rails_helper"

RSpec.describe ProductVariant, type: :model do
  # Build shared fixtures
  let(:article) { create(:article, name: "Shirt") }
  let(:design)  { create(:design,  name: "Plain") }
  let(:color)   { create(:color,   name: "White") }
  let(:size)    { create(:size,    number: 20) }

  # ------------------------------------------------------------------ #
  # Associations                                                         #
  # ------------------------------------------------------------------ #
  describe "associations" do
    it { is_expected.to belong_to(:article) }
    it { is_expected.to belong_to(:design) }
    it { is_expected.to belong_to(:size) }

    it "belongs_to color (optional)" do
      variant = build(:product_variant, article: article, design: design,
                      size: size, color: nil)
      expect(variant).to be_valid
    end
  end

  # ------------------------------------------------------------------ #
  # Uniqueness — duplicate WITH color rejected                          #
  # ------------------------------------------------------------------ #
  describe "uniqueness with color set" do
    it "rejects a duplicate article/design/color/size combination" do
      create(:product_variant, article: article, design: design,
             color: color, size: size)
      duplicate = build(:product_variant, article: article, design: design,
                        color: color, size: size)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:size_id]).to be_present
    end
  end

  # ------------------------------------------------------------------ #
  # Uniqueness — duplicate with color: nil rejected                     #
  # ------------------------------------------------------------------ #
  describe "uniqueness with color nil" do
    it "rejects a duplicate article/design/size combination when color is nil" do
      create(:product_variant, article: article, design: design,
             color: nil, size: size)
      duplicate = build(:product_variant, article: article, design: design,
                        color: nil, size: size)
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:size_id]).to be_present
    end
  end

  # ------------------------------------------------------------------ #
  # find_or_create_for — idempotent, color set                         #
  # ------------------------------------------------------------------ #
  describe ".find_or_create_for" do
    context "with a color" do
      it "creates exactly one row on first call and returns the same row on second call" do
        v1 = ProductVariant.find_or_create_for(article: article, design: design,
                                               color: color, size: size)
        v2 = ProductVariant.find_or_create_for(article: article, design: design,
                                               color: color, size: size)
        expect(v1.id).to eq(v2.id)
        expect(ProductVariant.where(article: article, design: design,
                                    color: color, size: size).count).to eq(1)
      end
    end

    context "with color nil" do
      it "creates exactly one row on first call and returns the same row on second call" do
        v1 = ProductVariant.find_or_create_for(article: article, design: design,
                                               color: nil, size: size)
        v2 = ProductVariant.find_or_create_for(article: article, design: design,
                                               color: nil, size: size)
        expect(v1.id).to eq(v2.id)
        expect(ProductVariant.where(article: article, design: design,
                                    color: nil, size: size).count).to eq(1)
      end
    end
  end

  # ------------------------------------------------------------------ #
  # label — auto-generated on create                                    #
  # ------------------------------------------------------------------ #
  describe "label generation" do
    it "generates ARTICLE-DESIGN-COLOR-SIZE label when color is present" do
      variant = ProductVariant.find_or_create_for(article: article, design: design,
                                                  color: color, size: size)
      expect(variant.label).to eq("SHIRT-PLAIN-WHITE-20")
    end

    it "generates ARTICLE-DESIGN-SIZE label (omitting color) when color is nil" do
      variant = ProductVariant.find_or_create_for(article: article, design: design,
                                                  color: nil, size: size)
      expect(variant.label).to eq("SHIRT-PLAIN-20")
    end

    it "handles multi-word names by joining with hyphen and upcasing" do
      multi_article = create(:article, name: "Nikker Suit")
      variant = ProductVariant.find_or_create_for(article: multi_article, design: design,
                                                  color: color, size: size)
      expect(variant.label).to eq("NIKKER-SUIT-PLAIN-WHITE-20")
    end
  end

  # ------------------------------------------------------------------ #
  # internal_code — auto-generated on create, unique                    #
  # ------------------------------------------------------------------ #
  describe "internal_code generation" do
    it "is present after create" do
      variant = ProductVariant.find_or_create_for(article: article, design: design,
                                                  color: color, size: size)
      expect(variant.internal_code).to be_present
    end

    it "is unique across different variants" do
      size2 = create(:size, number: 22)
      v1 = ProductVariant.find_or_create_for(article: article, design: design,
                                              color: color, size: size)
      v2 = ProductVariant.find_or_create_for(article: article, design: design,
                                              color: color, size: size2)
      expect(v1.internal_code).not_to eq(v2.internal_code)
    end
  end

  # ------------------------------------------------------------------ #
  # source_type enum                                                     #
  # ------------------------------------------------------------------ #
  describe "source_type enum" do
    it "defaults to manufactured" do
      variant = build(:product_variant, article: article, design: design,
                      color: color, size: size)
      expect(variant.source_type).to eq("manufactured")
    end

    it "accepts purchased_own_label" do
      variant = build(:product_variant, article: article, design: design,
                      color: color, size: size, source_type: :purchased_own_label)
      expect(variant).to be_valid
      expect(variant.source_type).to eq("purchased_own_label")
    end

    it "accepts purchased_no_label" do
      variant = build(:product_variant, article: article, design: design,
                      color: color, size: size, source_type: :purchased_no_label)
      expect(variant).to be_valid
      expect(variant.source_type).to eq("purchased_no_label")
    end
  end

  # ------------------------------------------------------------------ #
  # Decimal columns & defaults                                           #
  # ------------------------------------------------------------------ #
  describe "decimal columns" do
    it "sale_price accepts a decimal value" do
      variant = build(:product_variant, article: article, design: design,
                      color: color, size: size, sale_price: 99.99)
      expect(variant.sale_price).to eq(BigDecimal("99.99"))
    end

    it "avg_cost defaults to 0" do
      expect(ProductVariant.new.avg_cost).to eq(0)
    end

    it "on_hand_qty defaults to 0" do
      expect(ProductVariant.new.on_hand_qty).to eq(0)
    end

    it "active defaults to true" do
      expect(ProductVariant.new.active).to be true
    end
  end

  # ------------------------------------------------------------------ #
  # Active Storage attachment                                            #
  # ------------------------------------------------------------------ #
  describe "photo attachment" do
    it "responds to photo" do
      variant = build(:product_variant, article: article, design: design,
                      color: color, size: size)
      expect(variant).to respond_to(:photo)
    end
  end

  # ------------------------------------------------------------------ #
  # StockMovement association                                            #
  # ------------------------------------------------------------------ #
  describe "stock_movements association" do
    it { is_expected.to have_many(:stock_movements) }
  end

  # ------------------------------------------------------------------ #
  # apply_movement! — weighted-average cost recompute                   #
  # ------------------------------------------------------------------ #
  describe "#apply_movement!" do
    let(:variant) do
      create(:product_variant, article: article, design: design,
             color: color, size: size)
    end

    context "from zero stock (first inbound)" do
      it "sets on_hand_qty and avg_cost to the inbound values" do
        variant.apply_movement!(quantity: 100, unit_cost: 480, stage: :finished)
        variant.reload
        expect(variant.on_hand_qty).to eq(100)
        expect(variant.avg_cost).to eq(BigDecimal("480.00"))
      end

      it "creates a StockMovement row linked to the variant" do
        expect {
          variant.apply_movement!(quantity: 100, unit_cost: 480, stage: :finished)
        }.to change { StockMovement.count }.by(1)

        mv = StockMovement.last
        expect(mv.stockable).to eq(variant)
        expect(mv.quantity).to eq(100)
        expect(mv.unit_cost).to eq(BigDecimal("480.00"))
        expect(mv.stage).to eq("finished")
      end
    end

    context "the canonical 100@480 → +50@495 → -30 worked example" do
      before do
        variant.apply_movement!(quantity: 100, unit_cost: 480, stage: :finished)
        variant.apply_movement!(quantity: 50,  unit_cost: 495, stage: :finished)
      end

      it "recomputes weighted-average avg_cost to exactly 485.00 after two inbounds" do
        variant.reload
        expect(variant.on_hand_qty).to eq(150)
        expect(variant.avg_cost).to eq(BigDecimal("485.00"))
      end

      it "leaves avg_cost unchanged after an outbound and decreases on_hand_qty" do
        variant.apply_movement!(quantity: -30, unit_cost: 0, stage: :finished)
        variant.reload
        expect(variant.on_hand_qty).to eq(120)
        expect(variant.avg_cost).to eq(BigDecimal("485.00"))
      end

      it "creates a StockMovement row for every apply_movement! call" do
        # 2 already created in before block
        expect(variant.stock_movements.count).to eq(2)

        variant.apply_movement!(quantity: -30, unit_cost: 0, stage: :finished)
        expect(variant.stock_movements.reload.count).to eq(3)
      end
    end

    context "outbound drives on_hand_qty negative (no guard at this layer)" do
      it "applies the movement and allows negative on_hand_qty" do
        variant.apply_movement!(quantity: -10, unit_cost: 0, stage: :finished)
        variant.reload
        expect(variant.on_hand_qty).to eq(-10)
      end
    end

    context "with an optional source" do
      it "stores the source on the created StockMovement" do
        # Use another variant as a polymorphic source (stand-in for any sourcing document)
        source_variant = create(:product_variant, article: article, design: design,
                                color: color, size: create(:size, number: 99))
        variant.apply_movement!(quantity: 20, unit_cost: 300, stage: :raw,
                                source: source_variant)
        mv = variant.stock_movements.last
        expect(mv.source).to eq(source_variant)
      end
    end
  end

  # ------------------------------------------------------------------ #
  # #recompute_stock! — replay excludes reversed movements (void primitive)
  # ------------------------------------------------------------------ #
  describe "#recompute_stock! with reversed movements" do
    let(:variant) do
      create(:product_variant, article: article, design: design,
             color: color, size: size)
    end

    it "restores prior quantity and avg_cost exactly when a later inbound is reversed" do
      variant.apply_movement!(quantity: 100, unit_cost: 480, stage: :finished)
      variant.apply_movement!(quantity: 50,  unit_cost: 495, stage: :finished)
      variant.reload
      expect(variant.avg_cost).to eq(BigDecimal("485.00"))

      # Void the second inbound (50 @ 495) and recompute by replay
      variant.stock_movements.order(:created_at, :id).last.update!(reversed: true)
      variant.recompute_stock!
      variant.reload

      expect(variant.on_hand_qty).to eq(100)
      expect(variant.avg_cost).to eq(BigDecimal("480.00"))
    end

    it "resets avg_cost to the new inbound cost after stock is fully drawn down" do
      variant.apply_movement!(quantity: 10, unit_cost: 480, stage: :finished)
      variant.apply_movement!(quantity: -10, unit_cost: 0, stage: :finished)
      variant.apply_movement!(quantity: 5,  unit_cost: 600, stage: :finished)
      variant.reload
      expect(variant.on_hand_qty).to eq(5)
      expect(variant.avg_cost).to eq(BigDecimal("600.00"))
    end
  end
end
