class Purchase < ApplicationRecord
  include Auditable

  # Raised when an own-label finished-goods purchase would consume more
  # cards/labels/tags than are in stock. Aborts and rolls back the purchase.
  InsufficientConsumablesError = Class.new(StandardError)

  # Raised when void! is called on an already-cancelled purchase.
  AlreadyVoidedError = Class.new(StandardError)

  # ------------------------------------------------------------------ #
  # Associations                                                         #
  # ------------------------------------------------------------------ #
  belongs_to :supplier, class_name: "Party"
  has_many :lines, class_name: "PurchaseLine", inverse_of: :purchase, dependent: :destroy
  has_one :journal_entry, as: :source

  # ------------------------------------------------------------------ #
  # Enums                                                                #
  # ------------------------------------------------------------------ #
  enum :purchase_type, { raw_material: 0, consumable: 1, finished_goods: 2 }
  enum :status, { active: 0, cancelled: 1 }
  # Only set for finished_goods purchases; nil otherwise.
  enum :finished_source, { own_label: 0, no_label: 1 }

  # ------------------------------------------------------------------ #
  # Validations                                                          #
  # ------------------------------------------------------------------ #
  validates :purchase_date, presence: true
  validates :paid_cash, :paid_bank, numericality: { greater_than_or_equal_to: 0 }
  validate :paid_not_exceeding_total

  # ------------------------------------------------------------------ #
  # Class methods — record! (one transactional path for every flow)      #
  # ------------------------------------------------------------------ #
  # Records a purchase end-to-end inside a single transaction: builds the
  # purchase + lines, applies weighted-average stock movements, posts ONE
  # balanced journal entry (Dr inventory / Cr cash·bank·A/P), and audits.
  # Anything invalid rolls the whole thing back.
  #
  # Per-flow inputs:
  #   raw_material:  raw_material: { name:, unit: }, quantity:, unit_cost:
  #   consumable:    items: [{ kind:, quantity:, total_cost: }, ...]
  #   finished_goods: article:, design:, finished_source:, colors:, price:, photo: (Task 8)
  def self.record!(supplier:, purchase_date:, purchase_type:,
                   paid_cash: 0, paid_bank: 0, notes: nil,
                   raw_material: nil, quantity: nil, unit_cost: nil,
                   items: nil,
                   article: nil, design: nil, finished_source: nil, colors: nil, price: nil, photo: nil)
    transaction do
      purchase = new(
        supplier: supplier, purchase_date: purchase_date, purchase_type: purchase_type,
        paid_cash: paid_cash, paid_bank: paid_bank, notes: notes, finished_source: finished_source
      )

      stock_ops     = [] # [{ stockable:, quantity:, unit_cost:, stage: }]
      debits        = [] # [[account, amount], ...]
      extra_credits = [] # [[account, amount], ...] (e.g. consumed branding)

      case purchase_type.to_s
      when "raw_material"
        rm   = RawMaterial.find_or_create_for(name: raw_material.fetch(:name), unit: raw_material.fetch(:unit))
        qty  = quantity.to_d
        cost = unit_cost.to_d
        purchase.lines.build(stockable: rm, quantity: qty, unit_cost: cost)
        stock_ops << { stockable: rm, quantity: qty, unit_cost: cost, stage: :raw }
        debits << [ ChartOfAccounts.inventory_raw, qty * cost ]

      when "consumable"
        total = BigDecimal("0")
        Array(items).each do |item|
          consumable = Consumable.find_by!(kind: item.fetch(:kind))
          qty  = item.fetch(:quantity).to_d
          unit = item.fetch(:total_cost).to_d / qty
          purchase.lines.build(stockable: consumable, quantity: qty, unit_cost: unit)
          stock_ops << { stockable: consumable, quantity: qty, unit_cost: unit, stage: :consumable }
          total += item.fetch(:total_cost).to_d
        end
        debits << [ ChartOfAccounts.inventory_consumables, total ]

      when "finished_goods"
        own_label = finished_source.to_s == "own_label"
        branding  = own_label ? Consumable.branding_cost_per_garment : BigDecimal("0")
        price_d   = price.to_d
        pieces    = 0

        Array(colors).each do |group|
          Array(group[:lines]).each do |line|
            qty = line[:quantity].to_i
            next unless qty.positive?

            variant = ProductVariant.find_or_create_for(
              article: article, design: design, color: group[:color], size: line[:size]
            )
            # Set source type only on brand-new variants — restocking an existing
            # SKU (e.g. one manufactured in a later phase) keeps its original source.
            if variant.previously_new_record?
              variant.update!(source_type: own_label ? :purchased_own_label : :purchased_no_label)
            end
            variant.photo.attach(photo) if photo.present? && !variant.photo.attached?

            purchase.lines.build(stockable: variant, quantity: qty, unit_cost: price_d)
            # Finished cost basis = price + per-garment branding (own-label only).
            stock_ops << { stockable: variant, quantity: qty.to_d, unit_cost: price_d + branding, stage: :finished }
            pieces += qty
          end
        end

        if own_label && pieces.positive?
          %i[card label tag].each do |kind|
            consumable = Consumable.find_by!(kind: kind)
            if consumable.on_hand_qty < pieces
              raise InsufficientConsumablesError,
                    "Not enough #{kind}s in stock (need #{pieces}, have #{consumable.on_hand_qty})"
            end
            stock_ops << { stockable: consumable, quantity: -pieces.to_d, unit_cost: 0, stage: :consumable }
          end
        end

        branding_total = branding * pieces
        debits << [ ChartOfAccounts.inventory_finished, (price_d * pieces) + branding_total ]
        extra_credits << [ ChartOfAccounts.inventory_consumables, branding_total ] if branding_total.positive?
      end

      purchase.save!
      stock_ops.each do |op|
        op[:stockable].apply_movement!(
          quantity: op[:quantity], unit_cost: op[:unit_cost], stage: op[:stage], source: purchase
        )
      end
      JournalEntry.post!(
        entry_date: purchase_date,
        memo:       "Purchase ##{purchase.id} (#{purchase_type})",
        source:     purchase,
        lines:      ledger_lines_for(purchase, debits, extra_credits)
      )
      purchase.log_audit(
        action: "created",
        before: {},
        after:  { purchase_type: purchase.purchase_type, total: purchase.total.to_s, status: purchase.status }
      )
      purchase
    end
  end

  # Builds the journal lines for a purchase: inventory debits + payment credits
  # (cash / bank / supplier A/P) + any extra credits (e.g. consumed branding).
  def self.ledger_lines_for(purchase, debits, extra_credits)
    lines = debits.map { |account, amount| { account: account, debit: amount, credit: 0 } }
    lines << { account: ChartOfAccounts.cash, debit: 0, credit: purchase.paid_cash } if purchase.paid_cash.positive?
    lines << { account: ChartOfAccounts.bank, debit: 0, credit: purchase.paid_bank } if purchase.paid_bank.positive?
    if purchase.credit_due.positive?
      lines << { account: ChartOfAccounts.accounts_payable, debit: 0, credit: purchase.credit_due, party: purchase.supplier }
    end
    extra_credits.each { |account, amount| lines << { account: account, debit: 0, credit: amount } if amount.positive? }
    lines
  end
  private_class_method :ledger_lines_for

  # ------------------------------------------------------------------ #
  # Public interface                                                     #
  # ------------------------------------------------------------------ #
  # Sum of line amounts (quantity × unit_cost). Computed from components so it
  # is correct even before child lines have persisted their line_total.
  def total
    lines.sum { |l| (l.quantity || 0).to_d * (l.unit_cost || 0).to_d }
  end

  # The portion owed to the supplier on credit (Accounts Payable).
  def credit_due
    total - paid_cash.to_d - paid_bank.to_d
  end

  # Voids the purchase: reverses its journal entry, flags its stock movements
  # reversed (so the weighted-average replay restores quantities and costs
  # exactly — including reinstating consumed consumables), marks it cancelled,
  # and audits. All in one transaction.
  def void!
    raise AlreadyVoidedError, "Purchase ##{id} is already cancelled" if cancelled?

    transaction do
      journal_entry&.reverse!

      movements   = StockMovement.where(source: self)
      stockables  = movements.map(&:stockable).uniq
      movements.update_all(reversed: true, updated_at: Time.current)
      stockables.each(&:recompute_stock!)

      update!(status: :cancelled)
      log_audit(action: "voided", before: { status: "active" }, after: { status: "cancelled" })
    end
  end

  private

  def paid_not_exceeding_total
    errors.add(:base, "paid amount exceeds purchase total") if credit_due.negative?
  end
end
