require "rails_helper"

RSpec.describe Purchase, type: :model do
  describe "associations & enums" do
    it { is_expected.to belong_to(:supplier).class_name("Party") }
    it { is_expected.to have_many(:lines).class_name("PurchaseLine") }

    it "defaults status to active" do
      expect(Purchase.new.status).to eq("active")
    end

    it "supports the three purchase types" do
      %w[raw_material consumable finished_goods].each do |type|
        expect(build(:purchase, purchase_type: type)).to be_valid
      end
    end

    it "supports own_label / no_label finished sources" do
      expect(build(:purchase, :finished_goods, finished_source: :own_label)).to be_valid
      expect(build(:purchase, :finished_goods, finished_source: :no_label)).to be_valid
    end
  end

  describe "#total and #credit_due" do
    let(:raw_material) { create(:raw_material) }

    let(:purchase) do
      p = build(:purchase, paid_cash: 10_000, paid_bank: 10_000)
      p.lines.build(stockable: raw_material, quantity: 150, unit_cost: 500) # 75,000
      p.save!
      p
    end

    it "totals the line amounts" do
      expect(purchase.total).to eq(BigDecimal("75000"))
    end

    it "computes credit_due as total minus cash and bank paid" do
      expect(purchase.credit_due).to eq(BigDecimal("55000"))
    end
  end

  describe "validations" do
    it "requires a purchase_date" do
      expect(build(:purchase, purchase_date: nil)).not_to be_valid
    end

    it "rejects paid amounts exceeding the total" do
      purchase = build(:purchase, paid_cash: 100, paid_bank: 0) # no lines → total 0
      expect(purchase).not_to be_valid
      expect(purchase.errors[:base]).to be_present
    end
  end

  # ------------------------------------------------------------------ #
  # .record! — raw-material & consumable flows                           #
  # ------------------------------------------------------------------ #
  describe ".record! (raw-material & consumable flows)" do
    before do
      ChartOfAccounts.seed!
      Consumables.seed!
    end

    let(:supplier) { create(:party, :material_supplier) }

    context "raw-material purchase split across cash / bank / credit" do
      subject(:purchase) do
        Purchase.record!(
          supplier:      supplier,
          purchase_date: Date.current,
          purchase_type: :raw_material,
          paid_cash:     10_000,
          paid_bank:     10_000,
          raw_material:  { name: "Double Tone Fabric", unit: :yard },
          quantity:      150,
          unit_cost:     500
        )
      end

      it "posts a balanced entry: Dr Inventory-Raw / Cr cash, bank, A/P" do
        purchase
        expect(ChartOfAccounts.inventory_raw.balance).to eq(BigDecimal("75000"))
        expect(ChartOfAccounts.cash.balance).to eq(BigDecimal("-10000"))
        expect(ChartOfAccounts.bank.balance).to eq(BigDecimal("-10000"))
        expect_books_balanced
      end

      it "records the supplier payable for the credit remainder" do
        purchase
        expect(supplier.balance).to eq(BigDecimal("55000"))
      end

      it "adds the fabric to raw stock at weighted-average cost" do
        purchase
        rm = RawMaterial.find_by(name: "Double Tone Fabric")
        expect(rm.on_hand_qty).to eq(BigDecimal("150"))
        expect(rm.avg_cost).to eq(BigDecimal("500.00"))
      end

      it "links the journal entry to the purchase as its source" do
        expect(purchase.journal_entry).to be_present
        expect(purchase.journal_entry.source).to eq(purchase)
      end
    end

    context "consumable purchase (cards / labels / tags) paid in cash" do
      subject(:purchase) do
        Purchase.record!(
          supplier:      supplier,
          purchase_date: Date.current,
          purchase_type: :consumable,
          paid_cash:     35_000,
          items: [
            { kind: :card,  quantity: 5000, total_cost: 20_000 },
            { kind: :label, quantity: 3000, total_cost: 9_000 },
            { kind: :tag,   quantity: 2000, total_cost: 6_000 }
          ]
        )
      end

      it "posts Dr Inventory-Consumables / Cr Cash and balances" do
        purchase
        expect(ChartOfAccounts.inventory_consumables.balance).to eq(BigDecimal("35000"))
        expect(ChartOfAccounts.cash.balance).to eq(BigDecimal("-35000"))
        expect_books_balanced
      end

      it "sets each consumable's weighted-average unit cost and derives Rs 10 branding" do
        purchase
        expect(Consumable.find_by(kind: :card).avg_cost).to eq(BigDecimal("4.00"))
        expect(Consumable.find_by(kind: :label).avg_cost).to eq(BigDecimal("3.00"))
        expect(Consumable.find_by(kind: :tag).avg_cost).to eq(BigDecimal("3.00"))
        expect(Consumable.branding_cost_per_garment).to eq(BigDecimal("10"))
      end
    end

    context "invalid input" do
      it "rolls back entirely when the resulting entry/purchase would be invalid" do
        expect {
          Purchase.record!(
            supplier:      supplier,
            purchase_date: Date.current,
            purchase_type: :raw_material,
            paid_cash:     999_999, # exceeds total → validation fails
            raw_material:  { name: "Orphan Fabric", unit: :yard },
            quantity:      1,
            unit_cost:     1
          )
        }.to raise_error(ActiveRecord::RecordInvalid)

        expect(Purchase.count).to eq(0)
        expect(JournalEntry.count).to eq(0)
        expect(RawMaterial.where(name: "Orphan Fabric").count).to eq(0)
      end
    end
  end

  # ------------------------------------------------------------------ #
  # .record! — finished-goods flow (own-label / no-label)                #
  # ------------------------------------------------------------------ #
  describe ".record! (finished-goods flow)" do
    before do
      ChartOfAccounts.seed!
      Consumables.seed!
      # Pre-stock consumables (card 4 / label 3 / tag 3 → branding Rs 10) so an
      # own-label purchase has cards/labels/tags to consume; posts Rs 35k to 1230.
      Purchase.record!(
        supplier: create(:party, :material_supplier),
        purchase_date: Date.current, purchase_type: :consumable, paid_cash: 35_000,
        items: [
          { kind: :card,  quantity: 5000, total_cost: 20_000 },
          { kind: :label, quantity: 3000, total_cost: 9_000 },
          { kind: :tag,   quantity: 2000, total_cost: 6_000 }
        ]
      )
    end

    let(:supplier) { create(:party, :fg_supplier) }
    let(:article)  { create(:article, name: "Shirt") }
    let(:design)   { create(:design,  name: "Plain") }
    let(:color)    { create(:color,   name: "Red") }
    let(:sizes)    { [ 18, 20, 22, 24, 26, 28 ].map { |n| create(:size, number: n) } }

    context "own-label (consumes consumables, capitalises branding)" do
      subject(:purchase) do
        Purchase.record!(
          supplier: supplier, purchase_date: Date.current, purchase_type: :finished_goods,
          finished_source: :own_label, paid_cash: 13_500,
          article: article, design: design, price: 450,
          colors: [ { color: color, lines: sizes.map { |s| { size: s, quantity: 5 } } } ] # 30 pcs
        )
      end

      it "capitalises price + branding into finished inventory and balances" do
        purchase
        expect(ChartOfAccounts.inventory_finished.balance).to eq(BigDecimal("13800"))     # 13,500 + 300
        expect(ChartOfAccounts.inventory_consumables.balance).to eq(BigDecimal("34700"))  # 35,000 − 300
        expect_books_balanced
      end

      it "sets variant cost basis to price + branding and the source type" do
        purchase
        v = ProductVariant.find_by!(article: article, design: design, color: color, size: sizes.first)
        expect(v.on_hand_qty).to eq(5)
        expect(v.avg_cost).to eq(BigDecimal("460.00")) # 450 + 10
        expect(v.source_type).to eq("purchased_own_label")
      end

      it "consumes one card/label/tag per piece" do
        purchase
        expect(Consumable.find_by(kind: :card).on_hand_qty).to eq(4970)  # 5000 − 30
        expect(Consumable.find_by(kind: :label).on_hand_qty).to eq(2970) # 3000 − 30
        expect(Consumable.find_by(kind: :tag).on_hand_qty).to eq(1970)   # 2000 − 30
      end
    end

    context "no-label (no consumable consumption)" do
      subject(:purchase) do
        Purchase.record!(
          supplier: supplier, purchase_date: Date.current, purchase_type: :finished_goods,
          finished_source: :no_label, paid_cash: 7_200,
          article: article, design: design, price: 600,
          colors: [ { color: color, lines: [ { size: sizes.first, quantity: 12 } ] } ]
        )
      end

      it "uses purchase price as the cost basis and leaves consumables untouched" do
        purchase
        v = ProductVariant.find_by!(article: article, design: design, color: color, size: sizes.first)
        expect(v.avg_cost).to eq(BigDecimal("600.00"))
        expect(v.source_type).to eq("purchased_no_label")
        expect(ChartOfAccounts.inventory_finished.balance).to eq(BigDecimal("7200"))
        expect(Consumable.find_by(kind: :card).on_hand_qty).to eq(5000)
        expect_books_balanced
      end
    end

    context "own-label with insufficient consumables" do
      it "raises and rolls back without creating variants or entries" do
        je_before = JournalEntry.count
        expect {
          Purchase.record!(
            supplier: supplier, purchase_date: Date.current, purchase_type: :finished_goods,
            finished_source: :own_label, paid_cash: 0,
            article: article, design: design, price: 450,
            colors: [ { color: color, lines: [ { size: sizes.first, quantity: 9_999 } ] } ]
          )
        }.to raise_error(Purchase::InsufficientConsumablesError)

        expect(ProductVariant.count).to eq(0)
        expect(JournalEntry.count).to eq(je_before)
      end
    end
  end

  # ------------------------------------------------------------------ #
  # #void! — reverse ledger + stock, restore exactly, mark cancelled     #
  # ------------------------------------------------------------------ #
  describe "#void!" do
    before do
      ChartOfAccounts.seed!
      Consumables.seed!
    end

    context "raw-material purchase" do
      let(:supplier) { create(:party, :material_supplier) }
      let!(:purchase) do
        Purchase.record!(
          supplier: supplier, purchase_date: Date.current, purchase_type: :raw_material,
          paid_cash: 10_000, paid_bank: 10_000,
          raw_material: { name: "Fabric X", unit: :yard }, quantity: 150, unit_cost: 500
        )
      end

      it "reverses the ledger, restores stock + supplier balance, marks cancelled, keeps books balanced" do
        rm = RawMaterial.find_by!(name: "Fabric X")
        expect(rm.on_hand_qty).to eq(150)
        expect(supplier.balance).to eq(BigDecimal("55000"))

        purchase.void!

        expect(purchase.reload).to be_cancelled
        expect(rm.reload.on_hand_qty).to eq(0)
        expect(ChartOfAccounts.inventory_raw.balance).to eq(0)
        expect(supplier.balance).to eq(0)
        expect_books_balanced
      end

      it "raises on a second void" do
        purchase.void!
        expect { purchase.void! }.to raise_error(Purchase::AlreadyVoidedError)
      end
    end

    context "own-label finished purchase" do
      before do
        Purchase.record!(
          supplier: create(:party, :material_supplier), purchase_date: Date.current,
          purchase_type: :consumable, paid_cash: 35_000,
          items: [
            { kind: :card,  quantity: 5000, total_cost: 20_000 },
            { kind: :label, quantity: 3000, total_cost: 9_000 },
            { kind: :tag,   quantity: 2000, total_cost: 6_000 }
          ]
        )
      end

      let(:fg_supplier) { create(:party, :fg_supplier) }
      let(:article)     { create(:article, name: "Shirt") }
      let(:design)      { create(:design,  name: "Plain") }
      let(:size)        { create(:size,    number: 20) }

      it "reinstates consumed cards/labels/tags and finished stock on void" do
        purchase = Purchase.record!(
          supplier: fg_supplier, purchase_date: Date.current, purchase_type: :finished_goods,
          finished_source: :own_label, paid_cash: 4_500,
          article: article, design: design, price: 450,
          colors: [ { color: nil, lines: [ { size: size, quantity: 10 } ] } ] # 10 pcs
        )
        expect(Consumable.find_by(kind: :card).on_hand_qty).to eq(4990) # 5000 − 10

        purchase.void!

        expect(Consumable.find_by(kind: :card).on_hand_qty).to eq(5000)
        expect(Consumable.find_by(kind: :tag).on_hand_qty).to eq(2000)
        variant = ProductVariant.find_by!(article: article, design: design, size: size, color: nil)
        expect(variant.on_hand_qty).to eq(0)
        expect_books_balanced
      end
    end
  end
end
