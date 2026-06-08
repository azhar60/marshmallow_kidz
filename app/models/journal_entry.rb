class JournalEntry < ApplicationRecord
  # Raised when reverse! is called on an entry that is already reversed, so
  # callers (e.g. later sale/purchase services) can rescue by type rather than
  # string-matching a message.
  AlreadyReversedError = Class.new(StandardError)

  # Enums
  enum :status, { posted: 0, reversed: 1 }

  # Associations
  belongs_to :source, polymorphic: true, optional: true
  belongs_to :reversed_by, class_name: "JournalEntry", optional: true
  has_many :lines, class_name: "JournalLine", inverse_of: :journal_entry, dependent: :destroy

  # Validations
  validates :entry_date, presence: true
  validate :must_balance

  # ---------------------------------------------------------------------------
  # Class methods
  # ---------------------------------------------------------------------------

  # Creates a balanced, persisted JournalEntry with the given lines inside a
  # single transaction. If the entry fails validation (e.g. unbalanced debits/
  # credits, fewer than 2 lines, or invalid individual lines) the transaction
  # is rolled back and ActiveRecord::RecordInvalid is raised — nothing persists.
  #
  # @param entry_date [Date]
  # @param memo       [String, nil]
  # @param source     [ApplicationRecord, nil]  polymorphic source object
  # @param lines      [Array<Hash>]  each Hash: { account:, debit: 0, credit: 0, party: nil }
  # @return           [JournalEntry]  the persisted entry
  def self.post!(entry_date:, lines:, memo: nil, source: nil)
    transaction do
      entry = new(entry_date: entry_date, memo: memo, source: source)
      lines.each do |l|
        attrs = { account: l[:account], debit: l[:debit] || 0, credit: l[:credit] || 0 }
        # Support passing either a party object or a raw party_id (used internally
        # by reverse! to avoid triggering AR class-lookup for the optional Party model).
        if l.key?(:party) && l[:party].present?
          attrs[:party] = l[:party]
        elsif l.key?(:party_id) && l[:party_id].present?
          attrs[:party_id] = l[:party_id]
        end
        entry.lines.build(attrs)
      end
      entry.save!
      entry
    end
  end

  # ---------------------------------------------------------------------------
  # Instance methods
  # ---------------------------------------------------------------------------

  # Creates a mirror (reversal) entry in which each line's debit and credit are
  # swapped, same accounts and parties. Marks the original entry as reversed
  # and links original.reversed_by → the new reversal entry.
  #
  # Reversal entry_date: uses the ORIGINAL entry's entry_date so that the
  # reversal lands in the same accounting period as the original posting.
  #
  # @return [JournalEntry]  the newly created, posted reversal entry
  # @raise  [RuntimeError]  if the entry has already been reversed
  def reverse!
    raise AlreadyReversedError, "JournalEntry ##{id} is already reversed" if reversed?

    # requires_new: true opens a real SAVEPOINT rather than joining an enclosing
    # transaction. This keeps the reversal atomic even when a caller (e.g. a sale
    # or purchase service) wraps reverse! in its own transaction: if update! below
    # fails, the just-inserted reversal entry + lines roll back instead of orphaning.
    transaction(requires_new: true) do
      reversal = self.class.post!(
        entry_date: entry_date,
        memo:       "Reversal of entry ##{id}",
        lines:      lines.map { |l|
          # Use party_id to avoid triggering an AR class-lookup for the optional
          # Party association (Party model may not yet exist in this phase).
          line_attrs = { account: l.account, debit: l.credit, credit: l.debit }
          line_attrs[:party_id] = l.party_id if l.party_id.present?
          line_attrs
        }
      )
      update!(status: :reversed, reversed_by: reversal)
      reversal
    end
  end

  private

  def must_balance
    active_lines = lines.reject(&:marked_for_destruction?)

    if active_lines.size < 2
      errors.add(:base, "must have at least 2 lines")
      return
    end

    total_debit  = active_lines.sum { |l| BigDecimal(l.debit.to_s) }
    total_credit = active_lines.sum { |l| BigDecimal(l.credit.to_s) }

    unless total_debit == total_credit
      errors.add(:base, "debits (#{total_debit}) must equal credits (#{total_credit})")
    end
  end
end
