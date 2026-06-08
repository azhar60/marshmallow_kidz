# Marshmallow Kidz ERP — System Design

*Design specification for a garments manufacturing & business management system*
*Date: 2026-06-03 · Status: Approved for planning*

## How to read this document

The client requirements (Requirements Document v1.0) describe a **complete garments-manufacturing ERP** spanning ~13 subsystems. That is too large to design or build in a single pass. This document therefore has two parts:

1. **Whole-system architecture & roadmap** (Sections 1–4) — the cross-cutting decisions and the phase ordering (A–G) for the entire ERP. This is shared context that every phase builds on.
2. **Phase A — Foundation, in detail** (Section 5) — the **only implementable scope of the first plan.** Phases B–G are described at roadmap level here; each will get its own spec → plan → build cycle later.

**The next step after this spec is a writing-plans cycle for Phase A only.** Phases B–G are roadmap, not yet ready for planning.

## 1. Context & goal

Marshmallow Kidz is a kids-garments manufacturing business in Lahore that currently uses the Vyapar Android app (free). Vyapar cannot model manufacturing (cutting, stitching, WIP, piece-rate wages, costing). This system replaces it with a purpose-built ERP covering raw material → cutting → stitching/job-work → finished goods → sale, plus full accounting.

Inputs available: the approved **HTML mockup** (defines look & feel, screen behaviour, role switching) and the **Requirements Document v1.0**. PKR only, non-taxable invoices, cloud-hosted.

## 2. Technology & stack decisions

These were decided during brainstorming and are fixed for the whole project:

| Area | Decision | Rationale |
|------|----------|-----------|
| Framework | Rails 8 (`~> 8.0.2`), Ruby 3.3.0 (rvm) | Requested; Ruby 3.3.0 available locally via rvm |
| Database | **PostgreSQL** | Multi-user financial app: concurrency, transactions, decimal precision, mature hosting |
| Architecture | Single Rails monolith, server-rendered HTML | No API split needed; matches mockup |
| Frontend | Hotwire (Turbo + Stimulus), importmap, Propshaft | Rails 8 defaults; mockup is server-rendered with modal forms |
| Styling | **Port the mockup's hand-written CSS as-is** via Propshaft | Pixel-matches the already-approved navy/yellow brand; no framework overhead |
| Auth | **Rails 8 built-in authentication generator** (`has_secure_password`, sessions) | Simple username/password; only two roles |
| Authorization | **Pundit** policies | Owner vs sales; matches superpowers Rails conventions |
| Money | **Decimal columns** (`decimal(12,2)`), PKR, shown as whole rupees | Exact, no float error; no sub-rupee values appear |
| Accounting | **True double-entry general ledger as source of truth** | Spec requires full double-entry; statements derived from the ledger always reconcile |
| Views | ViewComponents | Repeated UI (KPI cards, grid builder, invoice, modals) |
| Background jobs / cache / cable | Solid Queue / Solid Cache / Solid Cable | Rails 8 defaults |
| Testing | RSpec + FactoryBot + Faker + Capybara | superpowers Rails testing conventions |
| Linting | rubocop-rails-omakase (Rails 8 default) | Convention |

### Out of scope (Version 1)

Tax/GST (invoices non-taxable), fabric wastage measurement during cutting, multi-location/branch, multi-currency.

## 3. Cross-cutting concerns (decided once, used everywhere)

- **Layering.** Thin ActiveRecord models for state & associations; **service/command objects** (`app/services`) for every business transaction (record sale, receive batch, void invoice, post payment) — each runs in a DB transaction and posts to the ledger, keeping controllers thin; Pundit policies; ViewComponents; Stimulus controllers (ported from the mockup's JS).
- **Money & formatting.** Decimal columns; a `Money`/format helper renders whole rupees (`Rs 27,360`).
- **Audit & void (no destructive deletes for transactions).** Every mutating service writes an `AuditLog` (who/when/action/before-after JSON). Transactional records are **voided/reversed**, never deleted: the original is kept and marked `cancelled`, and a *reversing* journal entry + reversing stock movements are posted. Master/reference data with no transactions can be hard-deleted; if used in transactions, deletion is blocked and the record is deactivated/hidden. A confirmation prompt summarises the effect before any delete/void. (§4.12)
- **Roles.** `owner` (full access) and `sales` (create sales/customers, view finished-goods stock; **no** edit/void, **no** finance/inventory/production/reports). Enforced by Pundit **and** nav/UI hiding, mirroring the mockup's `applyRole`.
- **Status.** Transactional records carry a `status` enum (`active`/`cancelled`).
- **Transactional, balanced services.** Each posts a balanced journal entry (Σdebits = Σcredits) or raises and rolls back. A reusable **trial-balance invariant** test asserts the books always balance.

## 4. Domain model & accounting engine (whole system)

### 4.1 Product & sizing (the SKU spine)

- `Article`, `Design`, `Color` — master option lists. New options addable **only** on Add-Finished-Stock and New-Production-Batch screens (per §4.2); everywhere else they are plain selection dropdowns.
- `Size` — single sizes (12–28) with measurements (length, chest, sleeve, neck) and age range.
- `SizeSet` + `SizeSetMembership` — a named set built **only** from existing single sizes (any combination). A set is purely a buy/sell convenience: selling/stocking one set = one piece of each included size. **Stock, quantities and returns are always tracked per individual size.**
- `ProductVariant` — the unique **Article·Design·Color·Size** SKU. Fields: human-readable `label` (e.g. `SHIRT-PLAIN-WHITE-20`), short sequential `internal_code`, `source_type` enum (manufactured / purchased-own-label / purchased-no-label), `sale_price`, weighted-average `avg_cost`, `on_hand_qty`, `active`, optional photo (Active Storage). `FindOrCreateVariant` service enforces one row per combination (find-or-create on every inbound). Color is optional.
  - *Note on `internal_code`:* it is simply a stable, unique short code generated automatically. No barcode scanning, label printing, or scanner hardware is in scope for any V1 phase; the field merely keeps the data model barcode-ready for a possible future addition (§4.2 of requirements). No barcode work is implied by this spec.

### 4.2 Inventory & stock movements

- `RawMaterial`/`StockItem` (fabric etc., by yard/meter) and `Consumable` (cards / labels / tags — each its own stock with weighted-avg unit cost).
- `StockMovement` — immutable record of physical stock changes for each stage (**raw → WIP → finished**): every purchase, production receipt, sale, return, and void posts movements. `on_hand_qty` and `avg_cost` are maintained from these via **weighted-average cost** (blends on each inbound at a new price). The **per-shirt tag cost** is derived from current consumable averages (e.g. card 4 + label 3 + tag 3 = Rs 10) and flows into finished-goods cost.

### 4.3 Parties

- `Party` — `party_type` enum (customer / material_supplier / jobwork_supplier / fg_supplier), `customer_kind` (wholesale/retail), phone, address, `opening_balance`, `active`. Balances are **derived from the GL** via a per-party control account (subledger), never a mutable column. Opening balance posts an opening journal entry on create.

### 4.4 Production

- `ProductionBatch` (in-house or job-work) issues fabric (moves raw → WIP at issue time); `CutOutput` per color/size (irregular cutting; fabric-cost-per-piece = fabric value ÷ total pieces cut); `Worker` + piece-rate `WageEntry` (per piece or per dozen); `BatchReceipt` moves WIP → finished with good / rejected / remaining quantities, adds tag cost on receipt, and finalises finished cost per piece (fabric + job-work + tag).

### 4.5 Sales

- `Invoice` (+ auto number `MK-n`) and `InvoiceLine` (per `ProductVariant`; a set line expands to per-size deductions on save); `SaleReturn` + `ReturnLine` (per individual size); `Payment` (invoice-level "receive" + general), each routed to cash or bank.

### 4.6 Accounting core (single source of financial truth)

- `Account` — chart of accounts, `account_type` enum (Asset / Liability / Equity / Income / Expense). Includes Cash in Hand, Bank, Inventory (raw/WIP/finished), A/R & A/P (with per-party subledger control accounts), Sales, COGS, Wages, Job-work, Expense categories, each Partner's Capital & Drawings, Donations & Charity, and Zakat-tagged drawings.
- `JournalEntry` + `JournalLine` (debit/credit, optional `party_id`). Model validation: **entry must balance to zero** and be non-empty. `status`: posted/reversed with `reversed_by` link.
- **Financial statements (P&L, Balance Sheet, cash/bank balances, party ledgers) are queries over journal lines** — they always reconcile because there is no parallel mutable balance to drift.

**Example automatic postings:**
- *Cash sale Rs 27,360:* Dr Cash 27,360 / Cr Sales 27,360; plus Dr COGS / Cr Finished Inventory at weighted-avg cost.
- *Fabric purchase Rs 75,000, paid 10,000 cash + 10,000 bank:* Dr Raw Inventory 75,000 / Cr Cash 10,000, Cr Bank 10,000, Cr A/P-supplier 55,000.
- *Void invoice:* a reversing journal entry + reversing stock movements; original kept as `cancelled`.

### 4.7 Users & audit

- `User` (username, `password_digest`, `role` enum owner/sales) + `Session`.
- `AuditLog` (polymorphic subject, user, action, before/after JSON, timestamp) written by a shared `Auditable` concern using `Current` attributes.

## 5. Phase A — Foundation (implementable scope of the first plan)

Phase A produces a running, logged-in, branded app with the accounting core, the SKU spine, parties, and the audit/stock plumbing — **but no business flows yet.** Everything in Phases B–G hangs off it. The accounting core lands here so every later subsystem simply posts journal entries rather than retrofitting double-entry.

### A.1 Project scaffold
- `~/marshmallow_kidz`, Ruby 3.3.0 (`.ruby-version` + rvm), `rails _8.0.2_ new . -d postgresql` (Propshaft, importmap, Hotwire, Solid Queue/Cache/Cable).
- Add gems: `rspec-rails`, `factory_bot_rails`, `faker`, `pundit`, `view_component`, `capybara`, `selenium-webdriver`. Configure RSpec, FactoryBot, system specs.
- Port the mockup's CSS into `app/assets/stylesheets` and the brand SVG logo. First git commit.

### A.2 Authentication & roles
- Rails 8 `bin/rails generate authentication` → `User` + `Session`. `role` enum (owner/sales). Seed one owner and one sales user.
- `ApplicationPolicy` + Pundit; controllers `verify_authorized`. Sales is restricted to Sales / Customers / Finished-goods-stock; owner sees everything — mirrors `applyRole`. Login and logout flows.

### A.3 Accounting core
- Migrations: `accounts`, `journal_entries`, `journal_lines` (decimal debit/credit, optional party). Balanced-entry validation on `JournalEntry`.
- `PostJournalEntry` service (transactional, validates balance) and `ReverseJournalEntry` service (posts the mirror, links back).
- `db/seeds` builds the standard chart of accounts.
- Query objects: `AccountBalance`, `TrialBalance` (used as a reusable test invariant).

### A.4 Product / SKU spine
- Migrations: `articles`, `designs`, `colors`, `sizes`, `size_sets`, `size_set_memberships`, `product_variants`, `stock_movements`.
- `FindOrCreateVariant` service (one row per Article·Design·Color·Size; generates `label` + sequential `internal_code`). Weighted-average `avg_cost`/`on_hand_qty` recomputed from `stock_movements`.
- **Seed the Marshmallow Kidz size chart in Phase A:** the single sizes 12–28 with their age ranges and measurements (length/chest/sleeve/neck), so `Size` data exists for all later phases.

### A.5 Parties
- Migration: `parties`. On create, opening balance posts an opening journal entry; balance derived from the party's control account.

### A.6 App shell & UI
- `ApplicationLayout` + nav ViewComponent reproducing the mockup sidebar, topbar, brand, and role-based menu visibility. Routed-but-empty placeholder screens for each module — **Dashboard, Sales & Invoicing, Inventory, Production, Customers & Suppliers, Payments & Cash, Reports** — matching the mockup's nav (filled in by Phases B–G). Stimulus controllers for searchable dropdowns and modals ported now for reuse later.

### A.7 Audit
- Migration: `audit_logs`. `Auditable` concern + `Current` attributes so services log who/what/before/after automatically.

### A.8 Testing (RSpec)
- Model specs: validations; balanced-entry rule; weighted-average recompute; find-or-create variant uniqueness.
- Policy specs: owner vs sales permissions.
- Request specs: authentication; role gating of routes.
- System spec: login → role-appropriate nav visible.
- Reusable **trial-balance invariant** helper (Σdebits = Σcredits across all entries) used by every later phase.

### A.9 Definition of done (Phase A)
Logged-in branded app; owner/sales roles enforced (UI + Pundit); chart of accounts seeded and balancing; can create/list parties, products, sizes, and sets; stock-movement + journal + audit plumbing proven by tests; empty module screens routed; green RSpec suite + clean linter.

## 6. Roadmap — Phases B–G (high level; each gets its own spec later)

- **Phase B — Purchasing & Inventory.** Fabric/raw-material purchases (qty × rate; split cash/bank/credit → A/P + raw inventory); cards/labels/tags consumables with derived per-shirt tag cost; Add Finished Stock (color-aware set/loose builder; purchased own-label/no-label source types); weighted-average revaluation; inventory listing with photos; stock report.
- **Phase C — Production.** New Production Batch (in-house & job-work), issue fabric → WIP, per-color cut output, fabric-cost-per-piece; in-house piece-rate workers & wages; Receive Batch (good/rejected/remaining, tag cost on receipt, finished-cost roll-up) → finished stock; WIP tracking & job-work supplier ledger.
- **Phase D — Sales & Invoicing.** New Sale (set/loose builder, live stock validation blocking overselling, two-way %/Rs discount, cash/credit/partial); auto invoice numbering (`MK-1`…); branded invoice view + print/PDF + WhatsApp share; sale returns per individual size (grouped by color, compact grid); invoice-level Receive Payment (Credit→Partial→Paid); customer ledgers/receivables.
- **Phase E — Payments, Cash/Bank & Accounting statements.** Payment history (in/out, method, account), daily & all-time summaries, cash↔bank transfers; expenses + user-defined categories; partner drawings + Zakat tagging; P&L, Balance Sheet, general ledgers surfaced as reports.
- **Phase F — Reporting & Dashboard.** Management dashboard (KPIs, charts) and the report set: daily sales, stock (raw/WIP/finished), production cost per article, profit per article, profit per customer, outstanding payable/receivable, worker output & wages, bank & cash position; audit-log report.
- **Phase G — Vyapar Data Migration.** Read the unencrypted SQLite inside the `.vyb` backup; map parties→Party, items→ProductVariant (as-is names), transactions→sales/purchases/payments; opening balances & stock; all migrated payments treated as Cash; run into a test environment, reconcile against Vyapar, then cut over.

## 7. Assumptions & open points

- Company logo supplied (in mockup); invoices use a clean standard branded layout.
- Kids size chart (12–28, age ranges, measurements) supplied by client — **seeded in Phase A** (see A.4).
- Piece-rate wage values are client-provided setup data (per piece/dozen, per article/worker).
- Chart-of-accounts structure to be confirmed with the client's accountant before Phase E (a sensible default is seeded in Phase A).
- Hosting is cloud-based; deployment specifics (Kamal/host) decided when the app is ready to ship.
- Invoice PDF generation approach (HTML print vs server-side PDF gem) finalised in Phase D.
