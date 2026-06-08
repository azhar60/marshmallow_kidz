require "rails_helper"

RSpec.describe JournalEntry, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:lines).class_name("JournalLine").dependent(:destroy) }
    it { is_expected.to belong_to(:source).optional }
    it { is_expected.to belong_to(:reversed_by).optional }
  end

  describe "status enum" do
    it do
      is_expected.to define_enum_for(:status)
        .with_values(posted: 0, reversed: 1)
        .backed_by_column_of_type(:integer)
    end

    it "defaults to posted" do
      entry = JournalEntry.new
      expect(entry.status).to eq("posted")
    end
  end

  describe "balance validation" do
    let(:debit_account)  { create(:account, code: "1000") }
    let(:credit_account) { create(:account, code: "2000") }

    context "when balanced with 2 lines" do
      it "is valid" do
        entry = build(:journal_entry, :balanced,
          debit_account: debit_account,
          credit_account: credit_account,
          amount: "500.00")
        expect(entry).to be_valid
      end
    end

    context "when unbalanced" do
      it "is invalid" do
        entry = build(:journal_entry)
        entry.lines.build(account: debit_account,  debit: "500.00", credit: "0.00")
        entry.lines.build(account: credit_account, debit: "0.00",   credit: "300.00")
        expect(entry).not_to be_valid
        expect(entry.errors[:base]).to be_present
      end
    end

    context "when lines balance in aggregate but a line is individually invalid" do
      it "is rejected (child line validations are enforced on save)" do
        entry = build(:journal_entry)
        # Both lines balance (Dr 100 == Cr 100 across the two), but each line
        # violates the XOR rule by carrying both a debit and a credit.
        entry.lines.build(account: debit_account,  debit: "100.00", credit: "100.00")
        entry.lines.build(account: credit_account, debit: "100.00", credit: "100.00")
        expect(entry).not_to be_valid
        expect(entry.errors[:lines]).to be_present
      end
    end

    context "when fewer than 2 lines" do
      it "is invalid with zero lines" do
        entry = build(:journal_entry)
        expect(entry).not_to be_valid
        expect(entry.errors[:base]).to be_present
      end

      it "is invalid with only one line" do
        entry = build(:journal_entry)
        entry.lines.build(account: debit_account, debit: "100.00", credit: "0.00")
        expect(entry).not_to be_valid
        expect(entry.errors[:base]).to be_present
      end
    end
  end

  describe "entry_date" do
    it "is required" do
      entry = build(:journal_entry, :balanced,
        debit_account: create(:account, code: "1001"),
        credit_account: create(:account, code: "2001"),
        amount: "100.00",
        entry_date: nil)
      expect(entry).not_to be_valid
      expect(entry.errors[:entry_date]).to be_present
    end
  end

  describe ".post!" do
    let(:cash_account)     { create(:account, code: "1100") }
    let(:revenue_account)  { create(:account, code: "4000") }

    let(:balanced_lines) do
      [
        { account: cash_account,    debit: "500.00", credit: "0.00" },
        { account: revenue_account, debit: "0.00",   credit: "500.00" }
      ]
    end

    context "when lines are balanced" do
      it "creates a persisted JournalEntry with status posted" do
        entry = JournalEntry.post!(entry_date: Date.current, lines: balanced_lines)
        expect(entry).to be_persisted
        expect(entry).to be_posted
      end

      it "creates the associated JournalLines" do
        entry = JournalEntry.post!(entry_date: Date.current, lines: balanced_lines)
        expect(entry.lines.count).to eq(2)
      end

      it "accepts optional memo and source" do
        source = create(:account, code: "9999")
        entry = JournalEntry.post!(
          entry_date: Date.current,
          memo: "Test memo",
          source: source,
          lines: balanced_lines
        )
        expect(entry.memo).to eq("Test memo")
        expect(entry.source).to eq(source)
      end

      it "preserves BigDecimal amounts exactly" do
        entry = JournalEntry.post!(entry_date: Date.current, lines: balanced_lines)
        debit_line = entry.lines.find { |l| BigDecimal(l.debit.to_s) > 0 }
        expect(BigDecimal(debit_line.debit.to_s)).to eq(BigDecimal("500.00"))
      end
    end

    context "when lines are unbalanced" do
      let(:unbalanced_lines) do
        [
          { account: cash_account,    debit: "500.00", credit: "0.00" },
          { account: revenue_account, debit: "0.00",   credit: "300.00" }
        ]
      end

      it "raises ActiveRecord::RecordInvalid" do
        expect {
          JournalEntry.post!(entry_date: Date.current, lines: unbalanced_lines)
        }.to raise_error(ActiveRecord::RecordInvalid)
      end

      it "rolls back — no JournalEntry rows are persisted" do
        expect {
          JournalEntry.post!(entry_date: Date.current, lines: unbalanced_lines)
        }.to raise_error(ActiveRecord::RecordInvalid)

        expect(JournalEntry.count).to eq(0)
      end

      it "rolls back — no JournalLine rows are persisted" do
        expect {
          JournalEntry.post!(entry_date: Date.current, lines: unbalanced_lines)
        }.to raise_error(ActiveRecord::RecordInvalid)

        expect(JournalLine.count).to eq(0)
      end
    end

    context "when fewer than 2 lines are supplied" do
      it "raises ActiveRecord::RecordInvalid and rolls back" do
        expect {
          JournalEntry.post!(
            entry_date: Date.current,
            lines: [ { account: cash_account, debit: "500.00", credit: "0.00" } ]
          )
        }.to raise_error(ActiveRecord::RecordInvalid)

        expect(JournalEntry.count).to eq(0)
        expect(JournalLine.count).to eq(0)
      end
    end
  end

  describe "#reverse!" do
    let(:cash_account)    { create(:account, code: "1200") }
    let(:expense_account) { create(:account, code: "5000") }

    let(:original_entry) do
      JournalEntry.post!(
        entry_date: Date.current,
        memo: "Original expense",
        lines: [
          { account: cash_account,    debit: "0.00",   credit: "250.00" },
          { account: expense_account, debit: "250.00", credit: "0.00" }
        ]
      )
    end

    it "returns a persisted reversal entry" do
      reversal = original_entry.reverse!
      expect(reversal).to be_persisted
    end

    it "the reversal is posted" do
      reversal = original_entry.reverse!
      expect(reversal).to be_posted
    end

    it "the reversal is balanced" do
      reversal = original_entry.reverse!
      total_debit  = reversal.lines.sum { |l| BigDecimal(l.debit.to_s) }
      total_credit = reversal.lines.sum { |l| BigDecimal(l.credit.to_s) }
      expect(total_debit).to eq(total_credit)
    end

    it "sets the original entry status to reversed" do
      original_entry.reverse!
      expect(original_entry.reload).to be_reversed
    end

    it "links original.reversed_by to the reversal entry" do
      reversal = original_entry.reverse!
      expect(original_entry.reload.reversed_by).to eq(reversal)
    end

    it "mirrors each line's debit/credit amounts (debit↔credit swapped)" do
      reversal = original_entry.reverse!

      original_entry.lines.each do |orig_line|
        mirror = reversal.lines.find { |r| r.account_id == orig_line.account_id }
        expect(BigDecimal(mirror.debit.to_s)).to  eq(BigDecimal(orig_line.credit.to_s))
        expect(BigDecimal(mirror.credit.to_s)).to eq(BigDecimal(orig_line.debit.to_s))
      end
    end

    it "preserves the same accounts in the reversal lines" do
      reversal = original_entry.reverse!
      original_account_ids = original_entry.lines.map(&:account_id).sort
      reversal_account_ids = reversal.lines.map(&:account_id).sort
      expect(reversal_account_ids).to eq(original_account_ids)
    end

    it "the reversal's own reversed_by is nil (only original points to reversal)" do
      reversal = original_entry.reverse!
      expect(reversal.reversed_by).to be_nil
    end

    context "when the entry has been already reversed" do
      it "raises on double-reversal" do
        original_entry.reverse!
        expect {
          original_entry.reverse!
        }.to raise_error(JournalEntry::AlreadyReversedError, /already reversed/)
      end
    end

    context "atomicity when reverse! runs inside an enclosing transaction" do
      it "leaves no orphaned reversal rows if the status update fails" do
        original_entry # create it before counting
        before_entries = JournalEntry.count
        before_lines   = JournalLine.count

        # Inject a fault: make the final update! raise, simulating a failure after
        # the reversal entry + lines have already been inserted. With a SAVEPOINT
        # (requires_new: true) those inserts must roll back even under an outer txn.
        allow(original_entry).to receive(:update!).and_raise(ActiveRecord::RecordInvalid.new(original_entry))

        expect {
          ActiveRecord::Base.transaction { original_entry.reverse! }
        }.to raise_error(ActiveRecord::RecordInvalid)

        expect(JournalEntry.count).to eq(before_entries)
        expect(JournalLine.count).to eq(before_lines)
      end
    end
  end
end
