require "rails_helper"

RSpec.describe Party, type: :model do
  subject(:party) { build(:party) }

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
  end

  describe "defaults" do
    it "defaults active to true" do
      expect(Party.new.active).to be true
    end

    it "defaults opening_balance to 0" do
      expect(Party.new.opening_balance).to eq(0)
    end
  end

  describe "party_type enum" do
    it do
      is_expected.to define_enum_for(:party_type)
        .with_values(
          customer:           0,
          material_supplier:  1,
          jobwork_supplier:   2,
          fg_supplier:        3
        )
        .backed_by_column_of_type(:integer)
    end
  end

  describe "customer_kind enum" do
    it do
      is_expected.to define_enum_for(:customer_kind)
        .with_values(wholesale: 0, retail: 1)
        .backed_by_column_of_type(:integer)
    end
  end

  describe "active scope" do
    it "returns only active parties" do
      active_party   = create(:party, :customer, name: "Active Customer", active: true)
      inactive_party = create(:party, :customer, name: "Old Customer",    active: false)

      expect(Party.active).to include(active_party)
      expect(Party.active).not_to include(inactive_party)
    end
  end

  describe "customer parties" do
    it "accepts a customer_kind for customers" do
      party = build(:party, :customer, customer_kind: :wholesale)
      expect(party).to be_valid
      expect(party.customer_kind).to eq("wholesale")
    end

    it "can be a retail customer" do
      party = build(:party, :customer, customer_kind: :retail)
      expect(party).to be_valid
    end
  end

  describe "supplier parties" do
    it "allows nil customer_kind for suppliers" do
      party = build(:party, :material_supplier, customer_kind: nil)
      expect(party).to be_valid
    end

    it "can be a jobwork supplier" do
      party = build(:party, :jobwork_supplier)
      expect(party).to be_valid
    end

    it "can be a fg supplier" do
      party = build(:party, :fg_supplier)
      expect(party).to be_valid
    end
  end

  describe "stored attributes" do
    it "stores opening_balance as a decimal" do
      ChartOfAccounts.seed!
      party = create(:party, :customer, name: "Bal Party", opening_balance: "5000.75")
      party.reload
      expect(party.opening_balance).to eq(BigDecimal("5000.75"))
    end

    it "stores phone and address" do
      party = create(:party, :customer, name: "Contact Party", phone: "0300-1234567", address: "123 Main St")
      party.reload
      expect(party.phone).to eq("0300-1234567")
      expect(party.address).to eq("123 Main St")
    end
  end

  describe "#record_opening_balance!" do
    before { ChartOfAccounts.seed! }

    context "when party is a customer" do
      let(:customer) { create(:party, :customer, name: "Ahmed Textiles", opening_balance: 10_000) }

      it "posts a JournalEntry sourced to the party" do
        expect(JournalEntry.where(source: customer).count).to eq(1)
      end

      it "debits Accounts Receivable" do
        ar = ChartOfAccounts.accounts_receivable
        entry = JournalEntry.where(source: customer).first!
        ar_line = entry.lines.find { |l| l.account_id == ar.id }
        expect(ar_line).to be_present
        expect(BigDecimal(ar_line.debit.to_s)).to eq(BigDecimal("10000"))
      end

      it "credits Opening Balance Equity" do
        obe = ChartOfAccounts.opening_balance_equity
        entry = JournalEntry.where(source: customer).first!
        obe_line = entry.lines.find { |l| l.account_id == obe.id }
        expect(obe_line).to be_present
        expect(BigDecimal(obe_line.credit.to_s)).to eq(BigDecimal("10000"))
      end

      it "tags the Accounts Receivable line with the party" do
        ar = ChartOfAccounts.accounts_receivable
        entry = JournalEntry.where(source: customer).first!
        ar_line = entry.lines.find { |l| l.account_id == ar.id }
        expect(ar_line.party).to eq(customer)
      end

      it "does NOT tag the Opening Balance Equity line with the party" do
        obe = ChartOfAccounts.opening_balance_equity
        entry = JournalEntry.where(source: customer).first!
        obe_line = entry.lines.find { |l| l.account_id == obe.id }
        expect(obe_line.party).to be_nil
      end

      it "keeps books balanced" do
        expect_books_balanced
      end
    end

    context "when party is a material_supplier" do
      let(:supplier) { create(:party, :material_supplier, name: "Fabric House", opening_balance: 5_000) }

      it "posts a JournalEntry sourced to the party" do
        expect(JournalEntry.where(source: supplier).count).to eq(1)
      end

      it "debits Opening Balance Equity" do
        obe = ChartOfAccounts.opening_balance_equity
        entry = JournalEntry.where(source: supplier).first!
        obe_line = entry.lines.find { |l| l.account_id == obe.id }
        expect(obe_line).to be_present
        expect(BigDecimal(obe_line.debit.to_s)).to eq(BigDecimal("5000"))
      end

      it "credits Accounts Payable" do
        ap = ChartOfAccounts.accounts_payable
        entry = JournalEntry.where(source: supplier).first!
        ap_line = entry.lines.find { |l| l.account_id == ap.id }
        expect(ap_line).to be_present
        expect(BigDecimal(ap_line.credit.to_s)).to eq(BigDecimal("5000"))
      end

      it "tags the Accounts Payable line with the party" do
        ap = ChartOfAccounts.accounts_payable
        entry = JournalEntry.where(source: supplier).first!
        ap_line = entry.lines.find { |l| l.account_id == ap.id }
        expect(ap_line.party).to eq(supplier)
      end

      it "keeps books balanced" do
        expect_books_balanced
      end
    end

    context "when opening_balance is zero" do
      let(:party) { create(:party, :customer, name: "Zero Balance Party", opening_balance: 0) }

      it "does NOT post any JournalEntry" do
        expect(JournalEntry.where(source: party).count).to eq(0)
      end
    end

    context "idempotency" do
      let(:customer) { create(:party, :customer, name: "Idempotent Party", opening_balance: 7_500) }

      it "does not double-post when called a second time" do
        customer.record_opening_balance!
        expect(JournalEntry.where(source: customer).count).to eq(1)
      end

      it "balance remains correct after double call" do
        customer.record_opening_balance!
        expect(customer.balance).to eq(BigDecimal("7500"))
      end
    end
  end

  describe "#balance" do
    before { ChartOfAccounts.seed! }

    context "for a customer" do
      let(:customer) { create(:party, :customer, name: "Balance Customer", opening_balance: 3_000) }

      it "returns debit minus credit over party-tagged lines" do
        expect(customer.balance).to eq(BigDecimal("3000"))
      end

      it "is positive when the customer owes us money" do
        expect(customer.balance).to be > 0
      end
    end

    context "for a supplier" do
      let(:supplier) { create(:party, :material_supplier, name: "Balance Supplier", opening_balance: 2_500) }

      it "returns credit minus debit over party-tagged lines" do
        expect(supplier.balance).to eq(BigDecimal("2500"))
      end

      it "is positive when we owe the supplier" do
        expect(supplier.balance).to be > 0
      end
    end

    context "for a party with no journal lines" do
      let(:party) { create(:party, :customer, name: "No Balance Party", opening_balance: 0) }

      it "returns zero" do
        expect(party.balance).to eq(BigDecimal("0"))
      end
    end

    context "for jobwork_supplier" do
      let(:supplier) { create(:party, :jobwork_supplier, name: "JW Supplier", opening_balance: 1_200) }

      it "equals opening_balance after posting" do
        expect(supplier.balance).to eq(BigDecimal("1200"))
      end
    end

    context "for fg_supplier" do
      let(:supplier) { create(:party, :fg_supplier, name: "FG Supplier", opening_balance: 800) }

      it "equals opening_balance after posting" do
        expect(supplier.balance).to eq(BigDecimal("800"))
      end
    end
  end
end
