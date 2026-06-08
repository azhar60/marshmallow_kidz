class Account < ApplicationRecord
  # Enums
  enum :account_type, { asset: 0, liability: 1, equity: 2, income: 3, expense: 4 }

  # Associations
  belongs_to :party, optional: true
  has_many :journal_lines, inverse_of: :account

  # Validations
  validates :name, presence: true
  validates :code, presence: true, uniqueness: true

  # Scopes
  scope :active, -> { where(active: true) }

  # ---------------------------------------------------------------------------
  # Class methods
  # ---------------------------------------------------------------------------

  # Returns the aggregate trial balance across ALL journal lines (both posted
  # and reversed entries) for entries on or before as_of.
  #
  # Counting all statuses is intentional: reverse! keeps the original entry as
  # `reversed` and creates a NEW posted mirror. Together they net to zero for
  # any affected account. Filtering to `posted` only would omit the original
  # lines and produce a phantom imbalance.
  #
  # @param as_of [Date]
  # @return [Hash] { debit: BigDecimal, credit: BigDecimal }
  def self.trial_balance(as_of: Date.current)
    scope = JournalLine.joins(:journal_entry)
                       .where(journal_entries: { entry_date: ..as_of })
    {
      debit:  scope.sum(:debit),
      credit: scope.sum(:credit)
    }
  end

  # ---------------------------------------------------------------------------
  # Instance methods
  # ---------------------------------------------------------------------------

  # Returns this account's running balance as of the given date.
  #
  # Balance = Σ(debit) − Σ(credit) over all journal lines for this account
  # whose journal entry has an entry_date <= as_of, regardless of entry status.
  # Positive result = net debit position (normal for asset/expense accounts).
  #
  # @param as_of [Date]
  # @return [BigDecimal]
  def balance(as_of: Date.current)
    scope = journal_lines.joins(:journal_entry)
                         .where(journal_entries: { entry_date: ..as_of })
    scope.sum(:debit) - scope.sum(:credit)
  end
end
