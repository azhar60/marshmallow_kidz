class JournalLine < ApplicationRecord
  # Associations
  belongs_to :journal_entry, inverse_of: :lines
  belongs_to :account
  belongs_to :party, optional: true

  # Validations
  validates :debit,  numericality: { greater_than_or_equal_to: 0 }
  validates :credit, numericality: { greater_than_or_equal_to: 0 }
  validate :exactly_one_side_positive

  # Public interface
  def signed_amount
    BigDecimal(debit.to_s) - BigDecimal(credit.to_s)
  end

  private

  def exactly_one_side_positive
    d = BigDecimal(debit.to_s)
    c = BigDecimal(credit.to_s)

    if d > 0 && c > 0
      errors.add(:base, "a line cannot have both debit and credit amounts")
    elsif d == 0 && c == 0
      errors.add(:base, "a line must have either a debit or a credit amount (not both zero)")
    end
  end
end
