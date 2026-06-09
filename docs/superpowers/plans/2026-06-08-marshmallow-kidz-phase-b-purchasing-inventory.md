# Marshmallow Kidz — Phase B (Purchasing & Inventory) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add purchasing (fabric/raw materials, cards/labels/tags consumables, purchased finished goods) and an inventory view to the Marshmallow Kidz ERP, with weighted-average costing, cash/bank/credit payment splits posting to the GL, supplier ledgers, and void+audit — all on a unified `Purchase` transaction over the Phase A stockable/ledger plumbing.

**Architecture:** Single Rails 8 monolith, PostgreSQL, Hotwire, Pundit, decimal money. Domain logic lives in models (`Purchase.record!`/`#void!`, `RawMaterial.find_or_create_for`, the shared `Stockable` concern, `Consumable.branding_cost_per_garment`) — the project's services-as-model-methods convention; **no `app/services`**. Every purchase posts one balanced `JournalEntry` (financial truth is GL-derived, never a mutable column). Transactions carry a `status` enum and are voided (reversed), never deleted. A unified `Purchase` + polymorphic `PurchaseLine` serves all three flows and becomes the template for `Invoice` in Phase D.

**Tech Stack:** Rails ~> 8.0.2, Ruby 3.3.0 (rvm — `rvm use 3.3.0` before any command; default shell Ruby 3.0.0 breaks bundler), PostgreSQL, RSpec + FactoryBot + Faker + Capybara/Selenium, Pundit, ViewComponent, importmap + Stimulus + Turbo, Propshaft.

**Spec:** `docs/superpowers/specs/2026-06-08-marshmallow-kidz-phase-b-purchasing-inventory-design.md`

---

## Conventions (executor loads these)

@superpowers:rails-model-conventions @superpowers:rails-migration-conventions @superpowers:rails-controller-conventions @superpowers:rails-policy-conventions @superpowers:rails-view-conventions @superpowers:rails-stimulus-conventions @superpowers:rails-testing-conventions @superpowers:rails-job-conventions

Apply throughout: index every FK; reversible migrations (test rollback); decimal for money; thin controllers that `authorize` and delegate; auth tests in policy specs only; system specs drive the real UI via Capybara (`accept_confirm` for void dialogs); ViewComponents for presentation (no `app/helpers`); Turbo-first (Stimulus only where HTML can't express it). Reuse the Phase A `expect_books_balanced` invariant (`spec/support/trial_balance.rb`) after every posting and every void.

## Phase A building blocks this plan reuses (do not rebuild)

- `JournalEntry.post!(entry_date:, memo:, source:, lines:)` and `entry.reverse!` (balanced double-entry, transactional).
- `Account` chart of accounts + `ChartOfAccounts` seeder; `Account#balance`, `Account.trial_balance`. Control-account locators `ChartOfAccounts.accounts_receivable/accounts_payable/opening_balance_equity`.
- `ProductVariant.find_or_create_for(article:, design:, size:, color:)`, `source_type` enum, `has_one_attached :photo`.
- `Party` (`party_type` incl. `material_supplier`/`fg_supplier`; GL-derived `#balance`).
- `StockMovement` (polymorphic `stockable` + `source`, `stage` enum).
- `Auditable` concern + `Current.user`; `AuditLog.record!`.
- Stimulus `searchable_dropdown` + `modal` controllers; ported mockup CSS; app shell + role-aware nav.

## File Structure (created/modified across the plan)

```
app/models/
  concerns/stockable.rb            # NEW: weighted-avg replay (extracted from ProductVariant)
  product_variant.rb               # MODIFY: include Stockable; drop inline costing
  stock_movement.rb                # MODIFY: stage += consumable; reversed scope; decimal qty
  raw_material.rb                  # NEW: stockable; find_or_create_for; unit enum
  consumable.rb                    # NEW: stockable; kind enum; branding_cost_per_garment
  consumables.rb                   # NEW: idempotent seeder module (like ChartOfAccounts)
  purchase.rb                      # NEW: header; record!; void!; total/credit_due; Auditable
  purchase_line.rb                 # NEW: polymorphic stockable line
  chart_of_accounts.rb             # MODIFY: add 1230 Inventory – Consumables
app/policies/
  purchase_policy.rb               # NEW: owner-only create/void
  inventory_policy.rb              # MODIFY: narrow what sales sees
app/controllers/
  purchases_controller.rb          # NEW: create (3 flows)
  purchase_cancellations_controller.rb  # NEW: void (state change as nested create)
  inventory_controller.rb          # MODIFY: load finished/raw/consumable for index
app/components/inventory/
  finished_goods_table_component.{rb,html.erb}   # NEW
  raw_materials_panel_component.{rb,html.erb}     # NEW
  consumables_panel_component.{rb,html.erb}       # NEW
app/javascript/controllers/
  stock_builder_controller.js      # NEW: per-color set/loose size-matrix builder
app/views/inventory/index.html.erb # MODIFY: panels + modal forms (ported mockup)
app/views/purchases/               # NEW: modal form partials (fabric / consumables / finished)
db/migrate/*                       # 5 migrations
db/seeds.rb                        # MODIFY: Consumables.seed! (COA seed already idempotent)
spec/models|policies|requests|system|components|factories/
```

## Task ordering & migration sequencing

Tasks 1–2 generalize the Phase A stock plumbing (a refactor of committed code + its specs). Tasks 3–5 add master/stockable data. Task 6 adds the transaction models. Tasks 7–9 are the core `record!`/`void!` behavior. Tasks 10–13 are authorization + controllers + UI. Task 14 is end-to-end + DoD. Each task ends green and committed.

---

## Task 1: Generalize StockMovement (decimal quantity, reversed flag, consumable stage)

**Files:**
- Create: `db/migrate/<ts>_generalize_stock_movements.rb`
- Modify: `app/models/stock_movement.rb`
- Test: `spec/models/stock_movement_spec.rb`

- [ ] **Step 1: Write the failing test**
Extend the StockMovement spec: `quantity` accepts a fractional value (e.g. `150.5`) and round-trips as a decimal; `stage` enum includes `consumable`; a `reversed` boolean defaults to `false`; scope `active` returns non-reversed and `reversed` returns reversed movements.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/stock_movement_spec.rb`
Expected: FAIL (no `reversed`; `consumable` not a valid stage; quantity is integer).

- [ ] **Step 3: Write the migration + model changes**
Migration (reversible up/down — `change_column` is not auto-reversible):
```ruby
class GeneralizeStockMovements < ActiveRecord::Migration[8.0]
  def up
    change_column :stock_movements, :quantity, :decimal, precision: 14, scale: 2, null: false
    add_column :stock_movements, :reversed, :boolean, null: false, default: false
    add_index  :stock_movements, :reversed
  end

  def down
    remove_index  :stock_movements, :reversed
    remove_column :stock_movements, :reversed
    change_column :stock_movements, :quantity, :integer, null: false
  end
end
```
In `StockMovement`: add `consumable` to the `stage` enum (integer-backed, next value — no migration needed for the value itself); add `active`/`reversed` scopes. Keep existing `quantity != 0` and `unit_cost >= 0` validations.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/stock_movement_spec.rb` then `bin/rails db:rollback && bin/rails db:migrate` to confirm reversibility.
Expected: PASS; rollback clean.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: generalize stock_movements (decimal qty, reversed flag, consumable stage)"
```

---

## Task 2: Extract the `Stockable` concern with replay-based weighted average

**Files:**
- Create: `app/models/concerns/stockable.rb`
- Modify: `app/models/product_variant.rb`
- Test: `spec/models/product_variant_spec.rb` (update for new signature/behaviour), `spec/models/stock_movement_spec.rb`

- [ ] **Step 1: Write the failing test**
Update/extend `product_variant_spec.rb` to the **replay** model (this converts the committed Phase A incremental behaviour — see spec §3.4): `apply_movement!(quantity:, unit_cost:, stage:, source:)` creates a movement and recomputes; `recompute_stock!` (no args) replays the variant's **active** movements ordered by `[created_at, id]` as a moving weighted average. Assert: the Phase A example (100 @ 480 then 50 @ 495 → `avg_cost` 485.00, `on_hand_qty` 150); an outbound reduces qty and leaves `avg_cost` unchanged; **flagging an inbound movement `reversed: true` and recomputing restores the prior qty and cost exactly** (the void primitive).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/product_variant_spec.rb`
Expected: FAIL (current `recompute_stock!` is incremental, no replay/reversed handling).

- [ ] **Step 3: Implement the concern + include it**
Create `app/models/concerns/stockable.rb` per @superpowers:rails-model-conventions (namespaced concern, `ActiveSupport::Concern`). Provide `apply_movement!(quantity:, unit_cost:, stage:, source:)` (creates a `StockMovement` for `self` and calls `recompute_stock!`, wrapped in a transaction) and `recompute_stock!` (replays `stock_movements.where(reversed: false).order(:created_at, :id)`: `on_hand_qty` = Σ signed quantities; `avg_cost` blended on each inbound, unchanged on outbound; persist via `update_columns`). Finished `on_hand_qty` is an integer column — round the decimal sum (the same contract applies to `Consumable.on_hand_qty`, also integer; its movements are always whole). Move the costing logic OUT of `ProductVariant` and `include Stockable`. Keep `find_or_create_for`, label/internal_code, `source_type`, `photo` on `ProductVariant`.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/models/product_variant_spec.rb spec/models/stock_movement_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "refactor: extract Stockable concern with replay-based weighted average"
```

---

## Task 3: Chart of accounts — add 1230 Inventory – Consumables

**Files:**
- Modify: `app/models/chart_of_accounts.rb`
- Test: `spec/models/chart_of_accounts_seed_spec.rb`

- [ ] **Step 1: Write the failing test**
Assert `ChartOfAccounts.seed!` creates an asset account `code: "1230"`, `name: "Inventory – Consumables"`, and that re-running stays idempotent (count unchanged).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/chart_of_accounts_seed_spec.rb`
Expected: FAIL (no 1230).

- [ ] **Step 3: Implement**
Add `{ code: "1230", name: "Inventory – Consumables", account_type: :asset }` to `ChartOfAccounts::ACCOUNTS` (1xxx asset band). Optionally add a `ChartOfAccounts.inventory_consumables` locator alongside the existing control-account helpers.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/models/chart_of_accounts_seed_spec.rb && bin/rails db:seed`
Expected: PASS; seed idempotent.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: add Inventory – Consumables (1230) to chart of accounts"
```

---

## Task 4: RawMaterial model

**Files:**
- Create: `app/models/raw_material.rb`, `db/migrate/<ts>_create_raw_materials.rb`
- Test: `spec/models/raw_material_spec.rb`, `spec/factories/raw_materials.rb`

- [ ] **Step 1: Write the failing test**
`RawMaterial`: normalized unique `name`; `unit` enum (`yard`, `meter`, `piece`, `spool`, `kilogram`); decimal `on_hand_qty`/`avg_cost` default 0; `active` default true + scope. `RawMaterial.find_or_create_for(name:, unit:)` returns the existing row (case/space-insensitive name match) or creates one; calling twice yields one row; it includes `Stockable` (responds to `apply_movement!`). Factory with explicit attributes.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/raw_material_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migration + model**
Migration:
```ruby
class CreateRawMaterials < ActiveRecord::Migration[8.0]
  def change
    create_table :raw_materials do |t|
      t.string  :name, null: false
      t.integer :unit, null: false
      t.decimal :on_hand_qty, precision: 14, scale: 2, null: false, default: 0
      t.decimal :avg_cost,    precision: 12, scale: 2, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :raw_materials, :name, unique: true
  end
end
```
Model: `normalizes :name`, `enum :unit`, validations, `active` scope, `include Stockable`, `find_or_create_for`.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/raw_material_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: RawMaterial stockable with find_or_create_for"
```

---

## Task 5: Consumable model + seeder + branding cost

**Files:**
- Create: `app/models/consumable.rb`, `app/models/consumables.rb`, `db/migrate/<ts>_create_consumables.rb`
- Modify: `db/seeds.rb`
- Test: `spec/models/consumable_spec.rb`, `spec/models/consumables_seed_spec.rb`, `spec/factories/consumables.rb`

- [ ] **Step 1: Write the failing test**
`Consumable`: `kind` enum (`card`, `label`, `tag`) unique; integer `on_hand_qty`, decimal `avg_cost`; includes `Stockable`. `Consumable.branding_cost_per_garment` = sum of the three kinds' `avg_cost` (0 when unset). `Consumables.seed!` idempotently creates the three kinds (re-run = same count). Factory with explicit kind.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/consumable_spec.rb spec/models/consumables_seed_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migration + model + seeder**
Migration:
```ruby
class CreateConsumables < ActiveRecord::Migration[8.0]
  def change
    create_table :consumables do |t|
      t.integer :kind, null: false
      t.integer :on_hand_qty, null: false, default: 0
      t.decimal :avg_cost, precision: 12, scale: 2, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :consumables, :kind, unique: true
  end
end
```
`Consumable`: `enum :kind`, `include Stockable`, `branding_cost_per_garment` class method. `Consumables` module with idempotent `seed!` (find_or_create each kind). Wire `Consumables.seed!` into `db/seeds.rb`.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/consumable_spec.rb spec/models/consumables_seed_spec.rb && bin/rails db:seed`
Expected: PASS; seed idempotent.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: Consumable stockable (card/label/tag) + seeder + branding cost"
```

---

## Task 6: Purchase + PurchaseLine models (structure only)

**Files:**
- Create: `app/models/purchase.rb`, `app/models/purchase_line.rb`, `db/migrate/<ts>_create_purchases.rb`, `db/migrate/<ts>_create_purchase_lines.rb`
- Test: `spec/models/purchase_spec.rb`, `spec/models/purchase_line_spec.rb`, factories

- [ ] **Step 1: Write the failing test**
`Purchase`: `belongs_to :supplier` (Party); `purchase_date`; `purchase_type` enum (`raw_material`, `consumable`, `finished_goods`); `status` enum (`active`, `cancelled`) default active; optional `finished_source` enum (`own_label`, `no_label`); decimal `paid_cash`/`paid_bank` default 0; `has_many :lines`; `has_one :journal_entry, as: :source`; includes `Auditable`. `#total` = Σ `lines.line_total`; `#credit_due` = `total − paid_cash − paid_bank` (validate ≥ 0). `PurchaseLine`: `belongs_to :purchase`, polymorphic `belongs_to :stockable`, decimal `quantity`/`unit_cost`/`line_total`; `line_total` set from quantity × unit_cost. (No `record!`/`void!` yet — structure + validations only.)

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/purchase_spec.rb spec/models/purchase_line_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migrations + models**
Migrations:
```ruby
class CreatePurchases < ActiveRecord::Migration[8.0]
  def change
    create_table :purchases do |t|
      t.references :supplier, null: false, foreign_key: { to_table: :parties }
      t.date    :purchase_date, null: false
      t.integer :purchase_type, null: false
      t.integer :status, null: false, default: 0
      t.integer :finished_source
      t.decimal :paid_cash, precision: 12, scale: 2, null: false, default: 0
      t.decimal :paid_bank, precision: 12, scale: 2, null: false, default: 0
      t.string  :notes
      t.timestamps
    end
  end
end

class CreatePurchaseLines < ActiveRecord::Migration[8.0]
  def change
    create_table :purchase_lines do |t|
      t.references :purchase, null: false, foreign_key: true
      t.references :stockable, polymorphic: true, null: false
      t.decimal :quantity,   precision: 14, scale: 2, null: false
      t.decimal :unit_cost,  precision: 12, scale: 2, null: false
      t.decimal :line_total, precision: 14, scale: 2, null: false
      t.timestamps
    end
  end
end
```
Models per @superpowers:rails-model-conventions (constants → associations → validations → scopes → callbacks → methods). Factories with explicit attributes + traits (`:raw_material`, `:consumable`, `:finished_goods`).

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/purchase_spec.rb spec/models/purchase_line_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: Purchase + PurchaseLine models (structure)"
```

---

## Task 7: `Purchase.record!` — raw-material & consumable flows

**Files:**
- Modify: `app/models/purchase.rb`
- Test: `spec/models/purchase_spec.rb`

- [ ] **Step 1: Write the failing test**
`Purchase.record!(...)` for the **raw_material** flow (supplier, date, payment split, one material name/unit/qty/rate) and the **consumable** flow (array of kind → qty + total cost) does, transactionally: find-or-create the stockable(s), build `PurchaseLine`s, `apply_movement!` each (stage `raw`/`consumable`), and post one balanced `JournalEntry` (`source: purchase`). Assert with `expect_books_balanced`:
- Fabric 150 @ 500 = 75,000, paid 10k cash + 10k bank: Dr `1200` 75,000 / Cr `1100` 10,000, `1110` 10,000, `2100`(supplier) 55,000; RawMaterial on_hand 150 @ 500; supplier `#balance` 55,000.
- Consumables 5000 cards@20,000 + 3000 labels@9,000 + 2000 tags@6,000 cash: Dr `1230` 35,000 / Cr `1100` 35,000; unit costs 4/3/3; `Consumable.branding_cost_per_garment` → 10.
- Unbalanced/invalid input rolls back (no Purchase, no movements, no entry).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/purchase_spec.rb -e record`
Expected: FAIL (no `record!`).

- [ ] **Step 3: Implement `record!` (raw + consumable)**
Class method `Purchase.record!` wraps everything in `transaction`: create the header; for each line resolve the stockable (`RawMaterial.find_or_create_for` / `Consumable` by kind), create the `PurchaseLine`, call `stockable.apply_movement!(quantity:, unit_cost:, stage:, source: purchase)`; build the GL lines (Dr the inventory account for the line's stockable type — raw→`1200`, consumable→`1230`; Cr `1100` paid_cash, `1110` paid_bank, `2100` party: supplier for `credit_due`) and `JournalEntry.post!(source: self, lines:)`; audit via the keyword form `log_audit(action: :created, before:, after:)` (the Phase A `Auditable#log_audit` takes keywords, not a positional action). Keep all logic in the model.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/models/purchase_spec.rb`
Expected: PASS; books balanced.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: Purchase.record! for raw-material and consumable purchases"
```

---

## Task 8: `Purchase.record!` — finished-goods flow (own-label / no-label)

**Files:**
- Modify: `app/models/purchase.rb`
- Test: `spec/models/purchase_spec.rb`

- [ ] **Step 1: Write the failing test**
`record!` for the **finished_goods** flow: input is article/design/`finished_source` + per-color size→qty + price per piece (+ optional photo). For each color×size: `ProductVariant.find_or_create_for(...)` with `source_type` from `finished_source`; create line at `unit_cost = price`.
- **no_label:** finished `apply_movement!` unit_cost = price; Dr `1220` (Σ price) / Cr payment split.
- **own_label:** finished unit_cost = price + `Consumable.branding_cost_per_garment`; consume 1 each of card/label/tag per piece (`apply_movement!` negative on each consumable); GL Dr `1220` (price+branding total) / Cr payment split (price total) + Cr `1230` (branding total). Assert the §4.3 example (30 pcs @ 450 own-label, branding 10 → Dr 1220 13,800 / Cr cash 13,500 + Cr 1230 300), variant avg_cost 460, consumables −30 each, `expect_books_balanced`.
- **Guard:** own_label with insufficient consumable stock raises and rolls back (no negative stock, no partial posting).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/purchase_spec.rb -e finished`
Expected: FAIL.

- [ ] **Step 3: Implement the finished-goods branch**
Extend `record!`: resolve variants via find-or-create, set `source_type`, attach `photo` to the created variants when provided. For own_label, check consumable availability first (raise a domain error if short), apply finished inbound at price+branding and consumable outbounds, and post the split GL (price → cash/bank/AP, branding → credit `1230`). Reuse the Task 7 posting path; only the debit composition + consumable consumption differ.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/models/purchase_spec.rb`
Expected: PASS; books balanced.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: Purchase.record! for purchased finished goods (own-label consumes consumables)"
```

---

## Task 9: `Purchase#void!` — reverse ledger + stock, mark cancelled

**Files:**
- Modify: `app/models/purchase.rb`
- Test: `spec/models/purchase_spec.rb`

- [ ] **Step 1: Write the failing test**
`purchase.void!` (transactional): `journal_entry.reverse!`; flag each of the purchase's `StockMovement`s `reversed: true` and `recompute_stock!` every affected stockable; set `status: :cancelled`; audit via `log_audit(action: :voided, before:, after:)` (keyword form). Assert for each flow: stockable qty + avg_cost restored **exactly** to pre-purchase values; supplier `#balance` returns to prior; own-label consumables reinstated; books balanced; re-voiding raises / is a no-op.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/purchase_spec.rb -e void`
Expected: FAIL.

- [ ] **Step 3: Implement `void!`**
Guard against double-void (return/raise if already `cancelled`). In a transaction: reverse the entry, `update_all(reversed: true)` on the purchase's movements (or per-movement), recompute each distinct stockable, set status, audit. Add a `#voidable?`/`#active?` predicate for the UI/policy.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/models/purchase_spec.rb`
Expected: PASS; `expect_books_balanced`.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: Purchase#void! reverses ledger + stock exactly, marks cancelled"
```

---

## Task 10: Authorization — PurchasePolicy + inventory narrowing

**Files:**
- Create: `app/policies/purchase_policy.rb`
- Modify: `app/policies/inventory_policy.rb`
- Test: `spec/policies/purchase_policy_spec.rb`, `spec/policies/inventory_policy_spec.rb`

- [ ] **Step 1: Write the failing test**
Per @superpowers:rails-policy-conventions (WHO-only). `PurchasePolicy`: owner may `create?`/`new?` and `void?` (the cancellation `create?`); sales may not. `InventoryPolicy`: both roles `index?`/`show?` (sales keeps the finished-goods view), but a cost-visibility predicate (e.g. `view_costs?`/`manage?`) is owner-only — used by the component to hide cost columns/panels/actions from sales.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/policies/purchase_policy_spec.rb spec/policies/inventory_policy_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement policies**
Thin, boolean-only, using the `ApplicationPolicy` role helpers (`owner?`). No state checks in the policy (voidability is a model concern, checked separately).

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/policies/purchase_policy_spec.rb spec/policies/inventory_policy_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: PurchasePolicy (owner-only) + inventory cost-visibility gating"
```

---

## Task 11: Controllers + routes — create (3 flows) + void

**Files:**
- Create: `app/controllers/purchases_controller.rb`, `app/controllers/purchase_cancellations_controller.rb`
- Modify: `config/routes.rb`
- Test: `spec/requests/purchases_spec.rb`

- [ ] **Step 1: Write the failing request specs (happy path, authorized owner)**
Per @superpowers:rails-testing-conventions (request specs = happy path, no auth-rule tests). As owner: `POST /purchases` with `purchase_type=raw_material` params creates a purchase + posts the entry (assert redirect + a Purchase exists + books balanced); same for `consumable` and `finished_goods`; `POST /purchases/:id/cancellation` voids it (status cancelled). 

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/requests/purchases_spec.rb`
Expected: FAIL (no routes/controllers).

- [ ] **Step 3: Implement routes + thin controllers**
Routes:
```ruby
resources :purchases, only: %i[create] do
  resource :cancellation, only: %i[create], controller: "purchase_cancellations"
end
```
`PurchasesController#create`: `authorize Purchase`; permit the flow params (branch on `purchase_type` to shape the typed payload); call `Purchase.record!(...)`; respond Turbo-first (redirect/refresh the inventory panel). `PurchaseCancellationsController#create`: load the purchase, `authorize @purchase, :void?`, `@purchase.void!`, respond. Thin — delegate to the model; let exceptions propagate. State change modeled as nested-resource create per @superpowers:rails-controller-conventions.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/requests/purchases_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: purchases controller (3 flows) + void via nested cancellation"
```

---

## Task 12: Inventory view — ViewComponents + index

**Files:**
- Create: `app/components/inventory/finished_goods_table_component.{rb,html.erb}`, `raw_materials_panel_component.{rb,html.erb}`, `consumables_panel_component.{rb,html.erb}`
- Modify: `app/controllers/inventory_controller.rb`, `app/views/inventory/index.html.erb`
- Test: `spec/components/inventory/*_spec.rb`

- [ ] **Step 1: Write the failing component specs**
Per @superpowers:rails-view-conventions (presentation logic in components, no helpers). `FinishedGoodsTableComponent`: renders Article·Design·Color·Source·Size·Stock·Sale Price for owner **with** an Avg Cost column, and for sales **without** cost (driven by a `show_costs:` arg). `RawMaterialsPanelComponent` / `ConsumablesPanelComponent`: render levels + (for consumables) the derived per-garment branding cost; both render only when costs are visible (owner).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/components/inventory`
Expected: FAIL.

- [ ] **Step 3: Implement components + index**
Build the three components (ported mockup markup/CSS classes). `InventoryController#index`: `authorize :inventory` (class), load finished variants (and raw/consumables for owner), pass role-derived `show_costs:` from the policy. View renders the finished table always; raw + consumable panels + Buy/Add action buttons only when permitted (use the policy, not inline role checks). Ask the policy/model — no association reaching in the view.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/components/inventory`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A && git commit -m "feat: inventory screen components (finished goods + raw + consumable panels)"
```

---

## Task 13: Purchase modal forms + stock-builder Stimulus controller

**Files:**
- Create: `app/javascript/controllers/stock_builder_controller.js`, `app/views/purchases/_fabric_form.html.erb`, `_consumables_form.html.erb`, `_finished_form.html.erb`
- Modify: `app/views/inventory/index.html.erb` (mount modals), `app/javascript/controllers/index.js` (register controller if needed)
- Test: covered by the Task 14 system spec (thin DOM controller; no business logic per @superpowers:rails-stimulus-conventions)

- [ ] **Step 1: Implement the three modal forms**
Port the mockup's Buy Fabric, Buy Cards/Labels/Tags, and Add Finished Stock forms as `form_with` partials posting to `purchases#create` (Turbo-first, hidden `purchase_type`). Use the Phase A `searchable_dropdown` for supplier/material/article/design/color and the `modal` controller to open/close. Highlight errored fields inline.

- [ ] **Step 2: Implement the stock-builder Stimulus controller**
Port the mockup's per-color set/loose size-matrix builder into `stock_builder_controller.js` — DOM-only: add a color's set/range or loose sizes to a running summary, build hidden inputs for the per-color/size quantities the controller submits. `disconnect()` cleans up listeners. No costing/business logic (server computes cost).

- [ ] **Step 3: Verify controllers register + forms render**
Run: load the Inventory screen in dev (owner), open each modal, confirm no JS console errors and the builder adds rows. Defer interaction assertions to Task 14.

- [ ] **Step 4: Commit**
```bash
git add -A && git commit -m "feat: purchase modal forms + per-color stock-builder Stimulus controller"
```

---

## Task 14: End-to-end system specs + DoD verification

**Files:**
- Create: `spec/system/purchasing_spec.rb`
- Test: the full suite + lint

- [ ] **Step 1: Write the failing system specs (drive the real UI)**
Per @superpowers:rails-testing-conventions (every action via Capybara; factory setup + initial `visit` only). As owner: open **Buy Fabric**, fill supplier/material/qty/rate + payment, submit → fabric appears in the Raw Materials panel and the books balance. Open **Add Finished Stock** (own-label), use the builder to add a color’s set, set price, submit → variants appear in the finished table with stock. Trigger **Void** on a purchase with `accept_confirm` → row reflects cancelled and stock restored. As sales: the Inventory screen shows finished quantities but **no** Avg Cost column, raw/consumable panels, or Buy/Add/Void actions.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/system/purchasing_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Wire up until green**
Connect the forms/components/controllers so the flows complete through the UI. No business logic in views/controllers — delegate to `Purchase.record!`/`#void!`.

- [ ] **Step 4: Run the full suite + lint**
Run:
```bash
bin/rails db:reset db:seed
bundle exec rspec
bin/rubocop
```
Expected: ALL green (incl. trial-balance invariant after every posting/void); linter clean.

- [ ] **Step 5: Verify Phase B Definition of Done**
Confirm (spec §8): owner can buy raw materials/consumables and add purchased finished stock through the Inventory modals; each posts a balanced entry, updates weighted-average stock, splits payment cash/bank/credit, and records supplier payables; branding cost derived live; own-label consumes consumables with correct cost basis; any Phase B purchase can be voided (reverse + restore exactly + audit); inventory shows finished + raw + consumable levels; sales sees finished quantities only; green RSpec + clean RuboCop.

- [ ] **Step 6: Commit**
```bash
git add -A && git commit -m "feat: purchasing system specs + Phase B complete"
```

---

## Notes for the executor

- **Ruby:** prefix every command with `rvm use 3.3.0` (default shell Ruby 3.0.0 fails bundler); PostgreSQL must be running.
- **Books always balance:** reuse `expect_books_balanced` (Phase A) in every spec that posts or voids.
- **Replay costing:** `recompute_stock!` is replay-based (Task 2) so voids restore exactly — never reintroduce incremental blending.
- **Domain logic in models:** `Purchase.record!`/`#void!`, `RawMaterial.find_or_create_for`, `Stockable`, `Consumable.branding_cost_per_garment` — not controllers, not `app/services`.
- **Void is state-as-CRUD:** the cancellation is a nested-resource create that calls `void!`; the policy checks WHO (`void?` → owner), the model checks voidability.
- **No business flows beyond purchasing:** sales/invoicing/payments are Phases D–E; WIP/cutting/stitching are Phase C. Phase B leaves the `wip` stage empty.
