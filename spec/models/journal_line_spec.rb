require "rails_helper"

RSpec.describe JournalLine, type: :model do
  subject(:line) { build(:journal_line) }

  describe "associations" do
    it { is_expected.to belong_to(:journal_entry) }
    it { is_expected.to belong_to(:account) }

    # party FK is deferred until Task 11 (parties table does not exist yet).
    # Verify the association is declared optional via reflection rather than
    # shoulda-matchers (which would try to instantiate the missing Party constant).
    it "declares belongs_to :party as optional" do
      reflection = JournalLine.reflect_on_association(:party)
      expect(reflection).not_to be_nil
      expect(reflection.options[:optional]).to be true
    end
  end

  describe "validations — non-negativity" do
    it "rejects negative debit" do
      line = build(:journal_line, debit: -1, credit: 0)
      expect(line).not_to be_valid
      expect(line.errors[:debit]).to be_present
    end

    it "rejects negative credit" do
      line = build(:journal_line, debit: 0, credit: -1)
      expect(line).not_to be_valid
      expect(line.errors[:credit]).to be_present
    end
  end

  describe "validations — exactly one side positive" do
    it "is valid when only debit is positive" do
      line = build(:journal_line, debit: "100.00", credit: "0.00")
      expect(line).to be_valid
    end

    it "is valid when only credit is positive" do
      line = build(:journal_line, debit: "0.00", credit: "100.00")
      expect(line).to be_valid
    end

    it "is invalid when both debit and credit are positive" do
      line = build(:journal_line, debit: "100.00", credit: "50.00")
      expect(line).not_to be_valid
      expect(line.errors[:base]).to be_present
    end

    it "is invalid when both debit and credit are zero" do
      line = build(:journal_line, debit: "0.00", credit: "0.00")
      expect(line).not_to be_valid
      expect(line.errors[:base]).to be_present
    end
  end

  describe "#signed_amount" do
    it "returns debit minus credit for a debit line" do
      line = build(:journal_line, debit: "200.00", credit: "0.00")
      expect(line.signed_amount).to eq(BigDecimal("200.00"))
    end

    it "returns negative amount for a credit line" do
      line = build(:journal_line, debit: "0.00", credit: "75.50")
      expect(line.signed_amount).to eq(BigDecimal("-75.50"))
    end
  end

  describe "party is optional" do
    it "is valid with party_id nil" do
      line = build(:journal_line, party_id: nil)
      expect(line).to be_valid
    end
  end
end
