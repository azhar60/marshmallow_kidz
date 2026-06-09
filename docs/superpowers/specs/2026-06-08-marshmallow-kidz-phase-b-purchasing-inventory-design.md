# Marshmallow Kidz ERP — Phase B: Purchasing & Inventory — System Design

*Design specification for the second phase of the Marshmallow Kidz ERP*
*Date: 2026-06-08 · Status: Approved for planning*

## How to read this document

This is the **Phase B** spec. It assumes the **Phase A foundation** is complete and committed: the double-entry accounting core (`Account`, `JournalEntry.post!`/`reverse!`, GL-derived balances, the `expect_books_balanced` invariant), the `Article·Design·Color·Size` product/SKU spine (`ProductVariant.find_or_create_for`), `Party` with GL-derived supplier balances, the polymorphic `StockMovement` + weighted-average costing, the `Auditable` + `Current.user` audit plumbing, Pundit owner/sales roles, and the branded app shell with a placeholder Inventory screen.

The parent design (`docs/superpowers/specs/2026-06-03-marshmallow-kidz-erp-design.md`, §6) scoped Phase B as: *"Fabric/raw-material purchases (qty × rate; split cash/bank/credit → A/P + raw inventory); cards/labels/tags consumables with derived per-shirt tag cost; Add Finished Stock (color-aware set/loose builder; purchased own-label/no-label source types); weighted-average revaluation; inventory listing with photos; stock report."* This document turns that bullet into an implementable design. **The next step after this spec is a writing-plans cycle for Phase B.**

Requirements covered: Requirements Document v1.0 §4.1 (Raw Material & Purchasing), §4.2 (Inventory Management), §4.6 (Purchased Finished Goods), and the relevant parts of §4.10 (cash/bank split on purchases) and §4.12 (void + audit).

## 1. Scope

### 1.1 In scope (Phase B)

- **Raw-material purchasing** — a flexible purchase of fabric **and any other bill-of-materials item** (thread, buttons, zippers, packaging) entered by free-text material name + unit + quantity × rate, find-or-created into raw-material stock. Multiple suppliers, payment split across cash/bank/credit, supplier ledger (payables) derived from the GL.
- **Branding consumables** — `Cards`, `Labels`, `Tags` as three separate consumable stock items, bought in bulk (quantity + total cost → weighted-average unit cost), with the per-garment branding cost (`card + label + tag`) derived live from current averages.
- **Add Finished Stock (purchased finished goods)** — the color-aware set/loose builder for purchased ready-made garments, with `purchased-own-label` (consumes 1 card + 1 label + 1 tag per piece, adding their cost) and `purchased-no-label` source types; optional article photo; payment split; finished-goods-supplier ledger.
- **Weighted-average revaluation** — restocking any stockable (raw, consumable, finished) at a new price blends its cost automatically.
- **Inventory screen** — finished-goods table (per the mockup) plus visibility of raw-material stock and consumable stock levels.
- **Void + audit** for all Phase B purchase transactions (reverse journal + reverse stock + mark `Cancelled` + confirmation + audit log).

### 1.2 Out of scope (deferred to later phases)

- **Full edit (reopen-and-reapply)** of purchases — only void is in Phase B; editing is a later consolidation.
- **WIP stage population, cutting, stitching, job-work, worker wages** — Phase C. The `wip` stock stage exists but stays empty in Phase B.
- **Consumption of non-branding BOM items** (thread/buttons/zippers into garments) — happens in production (Phase C). Phase B only *purchases* them into raw stock.
- **The formal multi-stage Stock Report** (Raw/WIP/Finished export) and dashboards — Phase F. Phase B shows current levels on the Inventory screen only.
- **Purchase returns** — not required by §4.1 functional requirements and absent from the mockup; deferred.
- **Configurable reorder thresholds** — Phase B shows current levels; no per-item reorder points (YAGNI).
- **Sales, invoicing, payments-in** — Phases D–E.

### 1.3 Decisions confirmed during brainstorming

1. **Materials scope:** fabric **+ generic raw materials** — one flexible raw-material purchase handles the whole BOM list via free-text name + unit, find-or-created into stock (no rigid catalog).
2. **Correction capability:** **void + audit now**, full reopen-and-edit later.
3. **Inventory view:** finished-goods table **+ raw and consumable level visibility**; WIP deferred to Phase C; formal Stock Report deferred to Phase F.
4. **Architecture:** a **unified `Purchase` + polymorphic `PurchaseLine`** over the three stockable types, with a single `record!`/`void!` path — not per-type purchase models. This becomes the template for `Invoice` in Phase D.

## 2. Architectural fit with Phase A

Phase B adds **no new architectural patterns** — it exercises the ones Phase A built:

- **Domain logic in models** (the project's "services-as-model-methods" convention): `Purchase.record!`, `Purchase#void!`, `RawMaterial.find_or_create_for`, the shared `Stockable` concern's `apply_movement!`/`recompute_stock!`, `Consumable.branding_cost_per_garment`. No `app/services` directory.
- **Double-entry GL as the single source of financial truth.** Every purchase posts one balanced `JournalEntry` via `JournalEntry.post!(source: purchase)`. Supplier payables and inventory values are **derived** from journal lines — no mutable balance columns.
- **Transactional records carry `status` (`active`/`cancelled`)** and are voided, never deleted, exactly like the parent spec's §3 audit/void rule.
- **Roles** enforced by Pundit (WHO-only) + nav/column hiding: purchasing and voiding are **owner-only**; sales retains a finished-goods-quantity view.
- **`expect_books_balanced`** (Phase A test invariant) is asserted after every posting and every void.

## 3. Domain model

### 3.1 New stockable models

Both new stockables include the extracted **`Stockable` concern** (§3.4) for weighted-average costing.

**`RawMaterial`** — fabric and any other BOM material.
- Fields: `name` (string, normalized, unique), `unit` (enum: `yard`, `meter`, `piece`, `spool`, `kilogram`, … — fixed per material at creation), `on_hand_qty` (**decimal(14,2)** — fabric is fractional), `avg_cost` (decimal(12,2), default 0), `active` (boolean, default true).
- `RawMaterial.find_or_create_for(name:, unit:)` — normalized-name find-or-create (one unit per material; the unit is locked once the material exists). Selected in the UI via a searchable dropdown with "+ add new", mirroring the mockup's Buy Fabric form.

**`Consumable`** — the fixed branding trio.
- Fields: `kind` (enum: `card`, `label`, `tag`; unique), `on_hand_qty` (integer, default 0), `avg_cost` (decimal(12,2), default 0), `active`.
- **Seeded** via an idempotent `Consumables.seed!` (find-or-create the three kinds), wired into `db/seeds.rb` alongside `ChartOfAccounts.seed!` and `SizeChart.seed!`.
- `Consumable.branding_cost_per_garment` = `card.avg_cost + label.avg_cost + tag.avg_cost` (the live "Rs 10/shirt" figure; updates automatically as purchases change the averages).

`ProductVariant` (finished goods, from Phase A) is the third stockable — unchanged except for including the same `Stockable` concern.

### 3.2 New transactional models

**`Purchase`** (header):
- `supplier` (belongs_to `Party`), `purchase_date` (date), `purchase_type` (enum: `raw_material`, `consumable`, `finished_goods` — records which flow created it; drives inventory account + UI), `status` (enum: `active`, `cancelled`, default `active`), `paid_cash` (decimal(12,2), default 0), `paid_bank` (decimal(12,2), default 0), `notes` (string, optional).
- For `finished_goods` purchases: `finished_source` (enum: `own_label`, `no_label`) — sets the created variants' `source_type` and decides whether consumables are consumed.
- `has_many :lines` (PurchaseLine), `has_one :journal_entry, as: :source`. (The reversing entry on void is tracked by Phase A's `JournalEntry#reversed_by`, so no separate `reversal_entry` association is needed.)
- `total` = Σ line totals (+ branding for own-label, see §4.3). `credit_due` = `total − paid_cash − paid_bank` (the A/P remainder; must be ≥ 0).
- Includes `Auditable`.

**`PurchaseLine`**:
- `purchase` (belongs_to), **`stockable`** (polymorphic: `RawMaterial` / `Consumable` / `ProductVariant`), `quantity` (decimal(14,2)), `unit_cost` (decimal(12,2)), `line_total` (decimal(14,2) = quantity × unit_cost).
- For finished own-label lines, `unit_cost` stores the **purchase price** paid to the FG supplier; the per-piece branding cost is added into the variant's blended `avg_cost` separately (§4.3) and posted from the consumables account, so the line still reflects what was actually paid to the supplier.

### 3.3 Changes to Phase A tables

- **`stock_movements.quantity`: `integer` → `decimal(14,2)`** (migration). Fabric is measured in fractional yards/meters; finished pieces remain whole values stored as decimals. `ProductVariant.on_hand_qty` stays `integer`; `RawMaterial.on_hand_qty` is `decimal`; `Consumable.on_hand_qty` is `integer`.
- **`stock_movements.stage` enum gains `consumable`** (alongside `raw`, `wip`, `finished`).
- **`stock_movements.reversed` (boolean, default false, indexed)** — set when a movement is voided. `recompute_stock!` replays only non-reversed movements (§3.4), so voids restore quantity and cost exactly. The movement row is kept for audit.

### 3.4 The `Stockable` concern (refactor)

Phase A implemented `apply_movement!` + weighted-average recompute on `ProductVariant` only. Phase B extracts this into a shared `app/models/concerns/stockable.rb` included by `ProductVariant`, `RawMaterial`, and `Consumable`:

- `apply_movement!(quantity:, unit_cost:, stage:, source:)` — creates a `StockMovement` and calls `recompute_stock!`, inside a transaction.
- `recompute_stock!` (takes no arguments) — **replays the stockable's active (non-reversed) movements ordered by `[created_at, id]`** (the `id` tiebreaker keeps same-transaction lines deterministic) as a moving weighted average: each inbound (qty > 0) blends `avg_cost = ((prev_qty·prev_avg) + (in_qty·in_cost)) / new_qty`; each outbound (qty < 0) reduces `on_hand_qty` and leaves `avg_cost` unchanged. `on_hand_qty` = Σ of active signed quantities (raw materials keep decimals; finished goods, whose movements are whole pieces, round into the integer column).
- **Why replay rather than incremental blend:** voiding a past purchase simply flags its movements `reversed`; replaying the survivors restores the exact prior cost and quantity (you cannot "un-blend" a moving average incrementally). Phase A's worked example still holds: 100 @ 480 then 50 @ 495 → 485.00.
- **Phase A impact:** this converts the existing `apply_movement!`/`recompute_stock!` from incremental (current `recompute_stock!(quantity:, unit_cost:)`) to replay-based — a refactor of committed code, not a purely additive change. The committed `spec/models/product_variant_spec.rb` is updated as part of Phase B to match the new signature/behaviour.

### 3.5 Chart-of-accounts addition

One new account added to the idempotent `ChartOfAccounts.seed!`:

- **`1230 Inventory – Consumables`** (asset) — holds card/label/tag stock value.

Raw materials post to the existing `1200 Inventory – Raw Material`; finished goods to `1220 Inventory – Finished Goods`; payables to `2100 Accounts Payable` (party-tagged); cash/bank to `1100`/`1110`. (Per the parent spec, the full COA is confirmed with the client's accountant before Phase E; this single addition is a sensible default until then.)

## 4. The three purchase flows + costing & GL postings

All three build a `Purchase` and call **`Purchase.record!`**, which, inside one DB transaction: (1) persists the header + lines; (2) for each line calls `stockable.apply_movement!(...)`; (3) posts one balanced `JournalEntry` (`source: purchase`); (4) writes an audit log. If anything fails (e.g. unbalanced entry, insufficient consumables), the whole transaction rolls back.

The credit/payment split is identical everywhere: `paid_cash` → Cr `1100`, `paid_bank` → Cr `1110`, remainder → Cr `2100 A/P` tagged to the supplier party. The debit side is the inventory account(s) for the lines.

### 4.1 Flow A — Buy Fabric / Raw Material

One line: `RawMaterial.find_or_create_for(name:, unit:)`, `quantity` (yd/m/etc.), `unit_cost` = rate. Stage `raw`.

*Example — 150 yd × Rs 500 = Rs 75,000, paid Rs 10,000 cash + Rs 10,000 bank, Rs 55,000 on credit:*
- Dr `1200 Inventory–Raw` 75,000 / Cr `1100 Cash` 10,000, Cr `1110 Bank` 10,000, Cr `2100 A/P (supplier)` 55,000.
- Stock: RawMaterial +150 @ 500 (weighted-average blend on restock).

### 4.2 Flow B — Buy Cards / Labels / Tags

Up to three consumable lines; each entered as **quantity + total cost** → `unit_cost = total ÷ quantity` (the mockup computes this). Stage `consumable`. Payment split as above.

*Example — 5,000 cards @ 20,000 (unit 4), 3,000 labels @ 9,000 (unit 3), 2,000 tags @ 6,000 (unit 3); total Rs 35,000 paid cash:*
- Dr `1230 Inventory–Consumables` 35,000 / Cr `1100 Cash` 35,000.
- Stock: card +5,000 @ 4, label +3,000 @ 3, tag +2,000 @ 3 (each weighted-averaged). `branding_cost_per_garment` becomes 4 + 3 + 3 = **Rs 10**, live.

### 4.3 Flow C — Add Finished Stock (purchased finished goods)

UI: pick Article + Design + `finished_source` (own-label / no-label); the **color-aware builder** adds, per color, a set/range (one of each size × a quantity) and/or loose single sizes, with quantities uneven across colors; purchase price per piece; payment split; optional photo. On save, each color × size resolves to `ProductVariant.find_or_create_for(article:, design:, color:, size:)` with `source_type` set from `finished_source`; one `PurchaseLine` per variant (`quantity`, `unit_cost` = purchase price).

**Cost basis & GL:**
- **No-label:** finished `unit_cost` = purchase price. Dr `1220 Inventory–Finished` (Σ price) / Cr cash/bank/AP. Each variant blends at the purchase price.
- **Own-label:** finished cost per piece = purchase price + `Consumable.branding_cost_per_garment`. Consumes **1 card + 1 label + 1 tag per piece** (outbound consumable movements). GL: Dr `1220` (price + branding total) / Cr cash/bank/AP (price total) + Cr `1230 Inventory–Consumables` (branding total) — branding value transfers from consumables into finished inventory. Variants blend at (price + branding).
- **Guard:** own-label requires sufficient consumable stock (≥ total pieces of each of card/label/tag). If short, `record!` raises and the whole purchase is blocked with a clear message (no negative consumable stock).

*Example — own-label, 30 pcs @ price 450, branding 10/pc, paid cash:*
- Effective finished cost 460/pc; price total 13,500; branding total 300.
- Dr `1220` 13,800 / Cr `1100 Cash` 13,500, Cr `1230` 300. (Balanced: 13,800 = 13,500 + 300.)
- Stock: each variant +qty @ 460; card/label/tag −30 each.

**Photo:** the optional uploaded image attaches to the finished `ProductVariant`(s) created/updated for that Article·Design·Color in this purchase (Active Storage `has_one_attached :photo`, already on `ProductVariant`).

**Source-type note:** if a variant already exists from a different source (e.g. manufactured in Phase C), restocking blends cost by weighted average and does **not** overwrite the original `source_type`. This edge case is acceptable for Phase B.

## 5. Void & audit

`Purchase#void!` (owner-only), in one transaction:
1. `journal_entry.reverse!` — posts the mirror entry (debits↔credits), marks the original `reversed`, links `reversed_by` (reverses inventory, cash/bank, and the supplier A/P line, so the supplier balance returns to its prior value).
2. Marks each of the purchase's `StockMovement`s `reversed: true` and calls `recompute_stock!` on every affected stockable — replaying the survivors restores quantity and `avg_cost` exactly (including reinstating consumed consumables for an own-label finished purchase).
3. Sets the purchase `status: :cancelled`.
4. Writes an `AuditLog` (`Voided`, before/after).

The UI shows a **confirmation prompt summarising the effect** before voiding (per §4.12), e.g. *"Void this fabric purchase? This removes 150 yd from raw stock and reverses Rs 75,000 from the ledger (Rs 55,000 from the supplier's payable)."*

## 6. Inventory UI & roles

**Inventory screen** (`inventory#index`), reusing the Phase A app shell, ported mockup CSS, and Stimulus controllers (searchable dropdown + modal):

- **Finished Goods** table (per the mockup): Article · Design · Color · Source · Size · Stock · Avg Cost · Sale Price. The headline panel.
- **Raw Materials** panel: name · unit · on-hand · avg cost.
- **Consumables** panel: card/label/tag · on-hand · avg unit cost · the derived per-garment branding cost.
- **Action buttons** (owner only) open modal forms ported from the mockup: **Buy Fabric**, **Buy Cards/Labels/Tags**, **Add Stock**. Forms submit Turbo-first; on success the modal closes and the relevant panel refreshes (Turbo Stream or re-render). Each voidable purchase row offers a **Void** action with the confirmation prompt.
- **New Stimulus controller** (`stock_builder_controller.js`) ports the mockup's per-color set/loose size-matrix builder (used by Add Finished Stock; the same pattern will serve sales in Phase D). Reuses Phase A's `searchable_dropdown` and `modal` controllers.

**Roles (Pundit + UI):**
- **Owner:** full access — all three panels with costs, all Buy/Add actions, void.
- **Sales:** finished-goods **quantities only** — no avg-cost column, no raw/consumable panels, no Buy/Add/void actions. (Refines the Phase A `inventory#index` grant, which currently allows sales the index; Phase B narrows what sales sees via the policy + component visibility.)
- **Authorization:** a `PurchasePolicy` (Pundit, WHO-only) gates `create`/`void` to owner. UI hiding (cost column, raw/consumable panels, Buy/Add/Void actions for sales) is **in addition to** — not instead of — the policy, so the server enforces the rule regardless of the rendered UI.

## 7. Testing strategy (RSpec)

- **Model specs:**
  - `RawMaterial.find_or_create_for` (normalized uniqueness, locked unit, decimal quantity); `Consumable` seed idempotency + `branding_cost_per_garment`.
  - `Stockable` concern weighted-average **replay** on all three stockables, including the Phase A example (100 @ 480 + 50 @ 495 → 485) and an interleaved outbound; exact restoration after a movement is flagged `reversed`.
  - `Purchase.record!` for each flow posts a **balanced** journal entry (assert `expect_books_balanced`), correct accounts, correct stock movements, and a derived supplier payable for the credit remainder.
  - Own-label finished: consumes 1 card+1 label+1 tag per piece, cost basis = price + branding, GL splits price vs branding (`1220` / `1230`), and the insufficient-consumables guard blocks + rolls back.
  - `Purchase#void!`: reverses the journal entry, flags movements, restores quantity/avg-cost exactly, returns the supplier balance, reinstates consumables (own-label), marks `cancelled`, writes the audit log, books still balanced.
- **Policy specs:** owner may create/void purchases and see costs; sales may not purchase/void and sees finished-goods quantities only.
- **Request/system specs:** Inventory screen renders the right panels per role; an end-to-end **system spec** drives Add Finished Stock (color builder → variants + stock + balanced ledger) and Buy Fabric via the real UI (Capybara), using `accept_confirm` for the void.
- **Seed spec:** updated COA seed includes `1230`; `Consumables.seed!` idempotent.

## 8. Definition of done (Phase B)

- Owner can buy raw materials (fabric + any BOM item), buy cards/labels/tags, and add purchased finished stock (own-label/no-label) through the Inventory screen's modal forms; each posts a balanced journal entry, updates weighted-average stock, splits payment across cash/bank/credit, and records a supplier payable where applicable.
- The per-garment branding cost is derived live from consumable averages; own-label finished stock consumes consumables and carries the correct cost basis.
- Any Phase B purchase can be voided (reverse ledger + stock, mark Cancelled, confirmation + audit), restoring quantities, costs, and supplier balances exactly.
- The Inventory screen shows finished goods (per mockup) plus raw-material and consumable levels; sales sees finished-goods quantities only; owner sees costs and actions.
- Green RSpec suite (including the trial-balance invariant after every posting/void) and clean RuboCop.

## 9. Assumptions & open points

- **COA:** the new `1230 Inventory – Consumables` account is a sensible default; final COA confirmed with the accountant before Phase E.
- **Edit (reopen-and-reapply)** of purchases is deferred; only void is provided in Phase B.
- **Photo** is per finished `ProductVariant`; one uploaded image attaches to the variants created for that Article·Design·Color in the purchase.
- **Non-branding BOM consumption** (thread/buttons/zippers/packaging into garments) arrives with production in Phase C; Phase B only purchases these into raw stock.
- **Reorder points** are not configurable in Phase B (levels are shown; thresholds are a possible later addition).

## 10. What this sets up for later phases

- **Phase C (Production)** consumes raw materials (issue fabric → WIP via the same `Stockable`/`StockMovement` plumbing), populates the `wip` stage, and uses `Consumable` consumption on Receive Batch — reusing the costing and consumable mechanics defined here.
- **Phase D (Sales)** reuses the unified-transaction template (`Purchase` → `Invoice`), the color-aware builder Stimulus controller, the payment split, and the same void/audit pattern.
