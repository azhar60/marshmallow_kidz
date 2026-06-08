class Party < ApplicationRecord
  include Auditable

  # Enums
  enum :party_type, { customer: 0, material_supplier: 1, jobwork_supplier: 2, fg_supplier: 3 }
  enum :customer_kind, { wholesale: 0, retail: 1 }

  # Validations
  validates :name, presence: true

  # Scopes
  scope :active, -> { where(active: true) }

  # Associations
  has_many :journal_lines, class_name: "JournalLine", foreign_key: :party_id

  # Callbacks
  after_create :record_opening_balance!, if: :opening_balance_positive?

  # ---------------------------------------------------------------------------
  # Public interface
  # ---------------------------------------------------------------------------

  # Posts a balanced opening JournalEntry for this party against the appropriate
  # control account, tagging the control line with this party.
  #
  # - Customer:  Dr Accounts Receivable (party tagged) / Cr Opening Balance Equity
  # - Supplier:  Dr Opening Balance Equity / Cr Accounts Payable (party tagged)
  #
  # Idempotent: a second call is a no-op (guards on existing source entry).
  # Zero opening_balance: no entry is posted.
  def record_opening_balance!
    return unless opening_balance_positive?
    return if JournalEntry.exists?(source: self)

    ar  = ChartOfAccounts.accounts_receivable
    ap  = ChartOfAccounts.accounts_payable
    obe = ChartOfAccounts.opening_balance_equity
    amt = opening_balance

    lines = if customer?
      [
        { account: ar,  debit: amt, credit: 0, party: self },
        { account: obe, debit: 0,   credit: amt }
      ]
    else
      [
        { account: obe, debit: amt, credit: 0 },
        { account: ap,  debit: 0,   credit: amt, party: self }
      ]
    end

    ActiveRecord::Base.transaction do
      JournalEntry.post!(
        entry_date: Date.current,
        memo:       "Opening balance for #{name}",
        source:     self,
        lines:      lines
      )
      log_audit(
        action: "opening_balance",
        before: {},
        after:  { opening_balance: opening_balance }
      )
    end
  end

  # Returns the GL-derived balance for this party from party-tagged JournalLines.
  #
  # Customer:  Σ(debit − credit)   — positive means they owe us
  # Supplier:  Σ(credit − debit)   — positive means we owe them
  def balance
    lines = JournalLine.where(party: self)
    total_debit  = lines.sum(:debit)
    total_credit = lines.sum(:credit)

    if customer?
      BigDecimal(total_debit.to_s) - BigDecimal(total_credit.to_s)
    else
      BigDecimal(total_credit.to_s) - BigDecimal(total_debit.to_s)
    end
  end

  private

  def opening_balance_positive?
    opening_balance.present? && opening_balance > 0
  end
end
