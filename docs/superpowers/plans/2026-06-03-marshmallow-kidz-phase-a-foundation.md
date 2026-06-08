# Marshmallow Kidz — Phase A (Foundation) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stand up the Rails 8 foundation for the Marshmallow Kidz ERP — a logged-in, branded app with owner/sales roles, a true double-entry accounting core, the Article·Design·Color·Size product/SKU spine, parties, and stock-movement + audit plumbing — with no business flows yet.

**Architecture:** Single Rails 8 monolith, PostgreSQL, Hotwire (Turbo + Stimulus), Propshaft (mockup CSS ported), Pundit authorization, decimal money. Domain logic lives in models per `superpowers:rails-model-conventions`; the spec's "service objects" are realized as model class/instance methods (`JournalEntry.post!`, `journal_entry.reverse!`, `ProductVariant.find_or_create_for`, `Party#record_opening_balance!`). Financial statements and party balances are **derived from journal lines** — never stored mutable. `active` is a boolean flag on reference/master data only (no transactional state records exist yet in Phase A).

**Tech Stack:** Rails ~> 8.0.2, Ruby 3.3.0 (rvm), PostgreSQL, RSpec + FactoryBot + Faker + Capybara/Selenium, Pundit, ViewComponent, importmap + Stimulus + Turbo, Propshaft.

**Spec:** `docs/superpowers/specs/2026-06-03-marshmallow-kidz-erp-design.md` (Phase A = Section 5).

---

## Conventions (executor loads these)

@superpowers:rails-model-conventions @superpowers:rails-migration-conventions @superpowers:rails-controller-conventions @superpowers:rails-policy-conventions @superpowers:rails-view-conventions @superpowers:rails-stimulus-conventions @superpowers:rails-testing-conventions @superpowers:rails-job-conventions

Apply throughout: index every FK; reversible migrations; decimal for money; thin controllers that `authorize`; auth tests in policy specs only; system specs drive the real UI via Capybara; ViewComponents (no custom helpers); Turbo-first (Stimulus only where HTML can't express it).

## File Structure (created across the plan)

```
app/
  models/
    user.rb, session.rb, current.rb         # auth (Rails 8 generator, adapted to username)
    audit_log.rb, concerns/auditable.rb     # audit trail
    account.rb                              # chart of accounts
    journal_entry.rb, journal_line.rb       # double-entry core
    article.rb, design.rb, color.rb         # product master options
    size.rb, size_set.rb, size_set_membership.rb
    product_variant.rb                      # the SKU
    stock_movement.rb                       # physical stock ledger
    party.rb                                # customers/suppliers
  policies/
    application_policy.rb, party_policy.rb, product_variant_policy.rb, ...
  controllers/
    application_controller.rb               # Pundit + verify_authorized + auth
    sessions_controller.rb                  # login/logout
    dashboard_controller.rb, sales_controller.rb, inventory_controller.rb,
    production_controller.rb, parties_controller.rb, payments_controller.rb,
    reports_controller.rb                   # placeholder module screens
  components/
    app_layout/ (sidebar_component, topbar_component)  # branded shell
  javascript/controllers/
    searchable_dropdown_controller.js, modal_controller.js
  views/layouts/application.html.erb
  assets/stylesheets/marshmallow.css        # ported mockup CSS
db/
  migrate/*, seeds.rb                       # chart of accounts + size chart + demo users
spec/
  models/, policies/, requests/, system/, components/, support/
```

---

## Task 1: Rails 8 app scaffold + test/lint toolchain

**Files:**
- Create: whole Rails app under `/Users/mac/marshmallow_kidz` (run `rails new . ...` in the existing git repo/dir), `Gemfile`, `.rspec`, `spec/rails_helper.rb`, `spec/spec_helper.rb`, `config/database.yml`
- Modify: `Gemfile`, `config/application.rb`

- [ ] **Step 1: Generate the app into the existing directory**
Run (rvm-selected Ruby 3.3.0; the dir already has `.git` and `.ruby-version`):
```bash
cd /Users/mac/marshmallow_kidz
rvm use 3.3.0
gem install rails -v 8.0.2
rails _8.0.2_ new . --database=postgresql --asset-pipeline=propshaft --skip-test --force
```
`--skip-test` (we use RSpec). `--force` is safe — only `.git`/`.ruby-version`/`docs/` pre-exist; review the overwrite prompt if any.

- [ ] **Step 2: Add gems and install**
Add to `Gemfile`: `view_component`, `pundit`; in `:development, :test` group: `rspec-rails`, `factory_bot_rails`, `faker`; in `:test`: `capybara`, `selenium-webdriver`, `shoulda-matchers`. Then:
```bash
bundle install
bin/rails generate rspec:install
```

- [ ] **Step 3: Configure RSpec support**
In `spec/rails_helper.rb`: require `capybara/rspec`; configure FactoryBot syntax methods (`config.include FactoryBot::Syntax::Methods`); configure Shoulda matchers; set Capybara JS driver to `:selenium_chrome_headless`. Create `spec/support/` and load it.

- [ ] **Step 4: Create databases and verify boot**
Run:
```bash
bin/rails db:create
bundle exec rspec   # 0 examples, 0 failures
bin/rails runner 'puts Rails.version'   # => 8.0.x
```
Expected: DB created; RSpec runs clean; version prints 8.0.x.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "chore: scaffold Rails 8 app with RSpec, FactoryBot, Pundit, ViewComponent"
```

---

## Task 2: Authentication (Rails 8 generator, adapted to username) + role

**Files:**
- Create (via generator): `app/models/user.rb`, `app/models/session.rb`, `app/models/current.rb`, `app/controllers/sessions_controller.rb`, auth concern, migrations
- Test: `spec/models/user_spec.rb`, `spec/requests/sessions_spec.rb`, `spec/factories/users.rb`

- [ ] **Step 1: Generate Rails 8 authentication**
```bash
bin/rails generate authentication
```
This creates `User`, `Session`, `Current`, an `Authentication` concern, and sessions/passwords controllers using `email_address` by default.

- [ ] **Step 2: Write failing User spec**
In `spec/models/user_spec.rb`, test: a User has a `username` (presence + uniqueness, case-insensitive), `has_secure_password`, and a `role` enum with values `owner` and `sales` defaulting to `sales`. Add role-predicate expectations (`owner?`, `sales?`). Create `spec/factories/users.rb` with explicit attributes and an `:owner` trait.

- [ ] **Step 3: Run test to verify it fails**
Run: `bundle exec rspec spec/models/user_spec.rb`
Expected: FAIL (no `username`/`role`).

- [ ] **Step 4: Adapt the generated auth to username + role (migration)**
Edit the generated users migration to use `username` instead of `email_address` and add role. Exact migration:
```ruby
class CreateUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :users do |t|
      t.string :username, null: false
      t.string :password_digest, null: false
      t.integer :role, null: false, default: 0
      t.timestamps
    end
    add_index :users, :username, unique: true
  end
end
```
Keep the generated `sessions` migration. In `User`: `has_secure_password`, `normalizes :username, with: ->(u) { u.strip.downcase }`, `validates :username, presence: true, uniqueness: true`, `enum :role, { sales: 0, owner: 1 }`. Update the generated `SessionsController` / `Authentication` concern to look users up by `username` (params key `username`). **Cleanup:** `grep -rn email_address app/ config/ db/` and replace/remove every reference — the generator scatters `email_address` across the model normalization, sessions controller params, and a passwords controller/mailer. Email-based **password reset is out of scope** for a username-only system, so remove the generated passwords controller, mailer, views, and their routes.

- [ ] **Step 5: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/user_spec.rb`
Expected: PASS.

- [ ] **Step 6: Write + pass request spec for login/logout**
In `spec/requests/sessions_spec.rb` (happy path only — no auth-rule tests here per testing conventions): posting valid credentials establishes a session and redirects; `DELETE` logs out. Implement until green.

- [ ] **Step 7: Commit**
```bash
git add -A
git commit -m "feat: username/password auth with owner/sales roles"
```

---

## Task 3: Pundit base + role helpers + controller authorization plumbing

**Files:**
- Create: `app/policies/application_policy.rb`
- Modify: `app/controllers/application_controller.rb`
- Test: `spec/policies/application_policy_spec.rb`

- [ ] **Step 1: Write failing ApplicationPolicy spec**
Test `ApplicationPolicy` exposes role helpers `owner?` (true only for owner users) and `owner_or_sales?` (true for any authenticated user), and that the default action predicates (`index?`, `show?`, `create?`, etc.) return sensible defaults (deny by default; override per policy).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/policies/application_policy_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement Pundit base + controller wiring**
Add `include Pundit::Authorization` to `ApplicationController`; add `before_action :require_authentication` (from auth concern), `after_action :verify_authorized` (except sessions), and a `rescue_from Pundit::NotAuthorizedError` → redirect with alert. Implement `ApplicationPolicy` with role helpers reading `user.owner?`. Per `superpowers:rails-policy-conventions`: policies check WHO only.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/policies/application_policy_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: Pundit authorization base with owner/sales role helpers"
```

---

## Task 4: Audit trail — Current, AuditLog, Auditable concern

**Files:**
- Create: `app/models/audit_log.rb`, `app/models/concerns/auditable.rb`, migration
- Modify: `app/models/current.rb` (add `user` accessor if not present), `ApplicationController` (set `Current.user`)
- Test: `spec/models/audit_log_spec.rb`

- [ ] **Step 1: Write failing AuditLog spec**
Test: `AuditLog` belongs to a polymorphic `subject` and a `user`, stores `action`, `before_state` and `after_state` as JSON, and timestamps. Test the `Auditable` concern records an audit entry when a including model is created/updated (e.g., a throwaway test model or `Party` once it exists — for now assert `AuditLog.record!` API).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/audit_log_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migration + models**
Migration (jsonb for state per migration conventions):
```ruby
class CreateAuditLogs < ActiveRecord::Migration[8.0]
  def change
    create_table :audit_logs do |t|
      t.references :subject, polymorphic: true, null: false, index: true
      t.references :user, null: true, foreign_key: true
      t.string  :action, null: false
      t.jsonb   :before_state, null: false, default: {}
      t.jsonb   :after_state,  null: false, default: {}
      t.datetime :created_at, null: false
    end
  end
end
```
`AuditLog` model + `AuditLog.record!(subject:, action:, before:, after:, user: Current.user)`. `Auditable` concern provides a `log_audit(action, before:, after:)` helper. Set `Current.user` in `ApplicationController` after authentication.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/audit_log_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: audit log infrastructure (Current.user + Auditable)"
```

---

## Task 5: Accounting — Account (chart of accounts)

**Files:**
- Create: `app/models/account.rb`, migration
- Test: `spec/models/account_spec.rb`, `spec/factories/accounts.rb`

- [ ] **Step 1: Write failing Account spec**
Test: `Account` has `name`, unique `code`, `account_type` enum (asset/liability/equity/income/expense), optional `party` (subledger control), `active` boolean default true. Scopes per type. Validation: name + code presence, code uniqueness.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/account_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migration + model**
Migration:
```ruby
class CreateAccounts < ActiveRecord::Migration[8.0]
  def change
    create_table :accounts do |t|
      t.string  :name, null: false
      t.string  :code, null: false
      t.integer :account_type, null: false
      t.references :party, null: true, foreign_key: true   # subledger control
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :accounts, :code, unique: true
  end
end
```
(Note: `party` reference is added now but `parties` table is created in Task 11 — sequence Task 11's migration before this one, or split the FK into Task 11. **Decision:** create `accounts` WITHOUT the party FK here; add `account.party` via a follow-up migration in Task 11 after `parties` exists.) Model: `enum :account_type, {...}`, scopes, validations.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/account_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: Account model (chart of accounts)"
```

---

## Task 6: Accounting — JournalEntry + JournalLine with balanced validation

**Files:**
- Create: `app/models/journal_entry.rb`, `app/models/journal_line.rb`, migrations
- Test: `spec/models/journal_entry_spec.rb`, `spec/models/journal_line_spec.rb`, factories

- [ ] **Step 1: Write failing specs**
`JournalLine`: belongs to `journal_entry` and `account`, optional `party`; has decimal `debit` and `credit` (default 0), and a `signed_amount` (= debit − credit). `JournalEntry`: has `entry_date`, `memo`, polymorphic optional `source`, `status` enum (posted/reversed) default posted, `has_many :lines`. **Validation: an entry must have ≥2 lines and Σdebit == Σcredit (balanced); otherwise invalid.** Test both a balanced (valid) and unbalanced (invalid) entry.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/journal_entry_spec.rb spec/models/journal_line_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migrations + models**
Migrations (decimal precision 14, scale 2):
```ruby
class CreateJournalEntries < ActiveRecord::Migration[8.0]
  def change
    create_table :journal_entries do |t|
      t.date    :entry_date, null: false
      t.string  :memo
      t.references :source, polymorphic: true, null: true, index: true
      t.integer :status, null: false, default: 0
      t.references :reversed_by, null: true, foreign_key: { to_table: :journal_entries }
      t.timestamps
    end
  end
end

class CreateJournalLines < ActiveRecord::Migration[8.0]
  def change
    create_table :journal_lines do |t|
      t.references :journal_entry, null: false, foreign_key: true
      t.references :account, null: false, foreign_key: true
      t.references :party, null: true, index: true   # FK added in Task 11 (parties not yet created)
      t.decimal :debit,  precision: 14, scale: 2, null: false, default: 0
      t.decimal :credit, precision: 14, scale: 2, null: false, default: 0
      t.timestamps
    end
  end
end
```
**Ordering note:** `journal_lines.party_id` is indexed here but its FK constraint is **deferred to Task 11** (the `parties` table doesn't exist yet), exactly like the `accounts.party` FK. Do NOT use `foreign_key: true` on `party` in this migration. Models: `JournalEntry` `validate :must_balance` (lines.sum(debit) == lines.sum(credit), and lines.size >= 2), `enum :status`. `JournalLine` validations (debit/credit ≥ 0, exactly one of debit/credit positive).

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/journal_entry_spec.rb spec/models/journal_line_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: JournalEntry/JournalLine with balanced double-entry validation"
```

---

## Task 7: Accounting — posting & reversing (model class/instance methods)

**Files:**
- Modify: `app/models/journal_entry.rb`
- Test: `spec/models/journal_entry_spec.rb`

- [ ] **Step 1: Write failing posting spec**
Test `JournalEntry.post!(entry_date:, memo:, source: nil, lines: [{account:, debit:/credit:, party:}])` creates a balanced, persisted entry in a transaction and raises (rolls back) if unbalanced. Test `entry.reverse!` creates a mirror entry (debits↔credits), sets the original `status: :reversed`, and links `reversed_by`. Assert the reversal itself balances.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/journal_entry_spec.rb -e post`
Expected: FAIL (no `post!`).

- [ ] **Step 3: Implement `post!` and `reverse!`**
Class method `post!` wraps creation in `transaction`, builds lines, calls `save!` (validation enforces balance). Instance `reverse!` builds the mirrored entry via `post!`, then updates self to `reversed`. Keep logic in the model per `superpowers:rails-model-conventions`.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/models/journal_entry_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: JournalEntry.post! and reverse! (transactional posting)"
```

---

## Task 8: Accounting — balances, trial balance & reusable invariant helper

**Files:**
- Modify: `app/models/account.rb`
- Create: `spec/support/trial_balance.rb` (shared expectation helper)
- Test: `spec/models/account_spec.rb`, `spec/models/trial_balance_spec.rb`

- [ ] **Step 1: Write failing balance specs**
Test `account.balance(as_of: date = Date.current)` = Σ(debit − credit) over its posted lines (sign-correct by account type for display can come later; balance returns the raw signed figure). Test a module/class method `Account.trial_balance(as_of:)` returns Σdebits and Σcredits across all posted lines and they are equal after any set of `post!` calls. Add `spec/support/trial_balance.rb` defining a shared helper/ matcher `expect_books_balanced` for reuse by every later phase.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/account_spec.rb spec/models/trial_balance_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement balance + trial balance**
`Account#balance(as_of:)` via `journal_lines` join filtered to posted entries and `entry_date <= as_of`. `Account.trial_balance(as_of:)` aggregates across posted lines. Use ActiveRecord aggregation (no raw SQL).

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/models/account_spec.rb spec/models/trial_balance_spec.rb`
Expected: PASS (books balance).

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: account balances + trial-balance invariant helper"
```

---

## Task 9: Chart of accounts seed

**Files:**
- Modify: `db/seeds.rb`
- Test: `spec/models/chart_of_accounts_seed_spec.rb` (loads the COA builder)

- [ ] **Step 1: Write failing seed spec**
Extract COA creation into an idempotent `ChartOfAccounts.seed!` (callable from seeds and tests). Test it creates the standard accounts exactly once (re-running does not duplicate) and that all required accounts exist: Cash in Hand, Bank, Inventory–Raw, Inventory–WIP, Inventory–Finished, Accounts Receivable, Accounts Payable, Sales, COGS, Wages, Job-work, Opening Balance Equity, Donations & Charity, plus per-partner Capital & Drawings placeholders.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/chart_of_accounts_seed_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement `ChartOfAccounts.seed!` + wire into seeds.rb**
`find_or_create_by!(code:)` for each account so it's idempotent. `db/seeds.rb` calls `ChartOfAccounts.seed!`.

- [ ] **Step 4: Run test + seed to verify**
Run: `bundle exec rspec spec/models/chart_of_accounts_seed_spec.rb && bin/rails db:seed && bin/rails runner 'puts Account.count'`
Expected: PASS; seed runs idempotently.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: idempotent chart-of-accounts seed"
```

---

## Task 10: Product master options — Article, Design, Color

**Files:**
- Create: `app/models/article.rb`, `app/models/design.rb`, `app/models/color.rb`, migrations
- Test: `spec/models/article_spec.rb` (+ design/color), factories

- [ ] **Step 1: Write failing specs**
Each of Article/Design/Color: unique `name`, `active` boolean default true, scope `active`. Color name optional-on-variant is handled in Task 12; here just the master models.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/article_spec.rb spec/models/design_spec.rb spec/models/color_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migrations + models**
Three near-identical migrations (`name` string null:false, unique index; `active` boolean default true). Models with validations + `active` scope.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/article_spec.rb spec/models/design_spec.rb spec/models/color_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: Article/Design/Color master option models"
```

---

## Task 11: Sizes, size sets, parties + COA party FK

**Files:**
- Create: `app/models/size.rb`, `app/models/size_set.rb`, `app/models/size_set_membership.rb`, `app/models/party.rb`, migrations (incl. `add_reference :accounts, :party`)
- Test: `spec/models/size_spec.rb`, `spec/models/size_set_spec.rb`, `spec/models/party_spec.rb`, factories

- [ ] **Step 1: Write failing specs**
- `Size`: unique `number`, `age_range`, decimal measurements `length/chest/sleeve/neck`, `active`.
- `SizeSet`: `name`, `has_many :sizes through: :size_set_memberships`; `piece_count` = membership count; selling/stocking a set = one of each member size (assert membership wiring + `piece_count`).
- `Party`: `party_type` enum (customer/material_supplier/jobwork_supplier/fg_supplier), `customer_kind` enum (wholesale/retail, nil for suppliers), `name`, `phone`, `address`, `opening_balance` decimal default 0, `active`. (Opening-balance posting is Task 14.)

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/size_spec.rb spec/models/size_set_spec.rb spec/models/party_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migrations + models**
Migrations: `sizes` (decimal precision 5 scale 2 for measurements), `size_sets`, `size_set_memberships` (refs size_set + size, unique composite index on `[:size_set_id, :size_id]`), `parties`. Plus add the **two deferred party FKs** (accounts + journal_lines) now that `parties` exists:
```ruby
class AddPartyToAccounts < ActiveRecord::Migration[8.0]
  def change
    add_reference :accounts, :party, null: true, foreign_key: true
  end
end

class AddPartyForeignKeyToJournalLines < ActiveRecord::Migration[8.0]
  def change
    # column + index already created in Task 6; just add the constraint
    add_foreign_key :journal_lines, :parties
  end
end
```
Models with enums, associations, `piece_count`, validations.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/size_spec.rb spec/models/size_set_spec.rb spec/models/party_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: Size/SizeSet/SizeSetMembership and Party models"
```

---

## Task 12: ProductVariant + find-or-create + label/internal_code

**Files:**
- Create: `app/models/product_variant.rb`, migration
- Test: `spec/models/product_variant_spec.rb`, factory

- [ ] **Step 1: Write failing spec**
Test: `ProductVariant` belongs to article/design/size and optional color; uniqueness on the `[article, design, color, size]` combination. **Include both cases:** a duplicate with a color set, AND a duplicate with `color: nil` (same article/design/size) — the latter exercises the partial unique index for null color. `ProductVariant.find_or_create_for(article:, design:, color:, size:)` returns the existing row or creates one, generating `label` (e.g. `SHIRT-PLAIN-WHITE-20`, or `SHIRT-PLAIN-20` when color is nil) and a unique sequential `internal_code`. Has `source_type` enum (manufactured / purchased_own_label / purchased_no_label), decimal `sale_price`, decimal `avg_cost` default 0, integer `on_hand_qty` default 0, `active`. Calling find-or-create twice (with and without color) each yields one row.

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/product_variant_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migration + model**
Migration: refs to article/design/size (null:false), color (null:true), `source_type` integer, `label` string, `internal_code` string, `sale_price`/`avg_cost` decimal(12,2), `on_hand_qty` integer default 0, `active`. Unique composite index on `[:article_id, :design_id, :color_id, :size_id]` (Postgres treats NULL color as distinct — add a partial unique index for the color-null case, or store a sentinel; **use two indexes**: composite unique where color_id IS NOT NULL, and a partial unique on `[:article_id,:design_id,:size_id] where color_id IS NULL`). Unique index on `internal_code`. Model: `find_or_create_for`, label/internal_code generation, enums, Active Storage `has_one_attached :photo`.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/product_variant_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: ProductVariant SKU with find-or-create + auto label/code"
```

---

## Task 13: StockMovement + weighted-average cost recompute

**Files:**
- Create: `app/models/stock_movement.rb`, migration
- Modify: `app/models/product_variant.rb` (apply movements → on_hand_qty + avg_cost)
- Test: `spec/models/stock_movement_spec.rb`, `spec/models/product_variant_spec.rb`

- [ ] **Step 1: Write failing spec**
Test: a `StockMovement` belongs to a polymorphic `stockable` (ProductVariant for finished, raw/consumable later), has `stage` enum (raw/wip/finished), signed integer `quantity`, decimal `unit_cost`, optional polymorphic `source`. **Weighted average:** posting an inbound movement updates the variant's `on_hand_qty` (+= qty) and `avg_cost` = ((old_qty·old_avg) + (in_qty·in_cost)) / new_qty; an outbound reduces `on_hand_qty` and leaves `avg_cost` unchanged. Test the worked example from the spec (100 @ 480 then 50 @ 495 → avg 485).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/stock_movement_spec.rb`
Expected: FAIL.

- [ ] **Step 3: Implement migration + model + recompute**
Migration: `stock_movements` (`stockable` polymorphic null:false, `stage` integer, `quantity` integer, `unit_cost` decimal(12,2) default 0, `source` polymorphic null:true). `ProductVariant#apply_movement!(quantity:, unit_cost:, stage:, source:)` recomputes weighted average inside a transaction. Keep recompute logic in the model.

- [ ] **Step 4: Run test to verify it passes**
Run: `bin/rails db:migrate && bundle exec rspec spec/models/stock_movement_spec.rb spec/models/product_variant_spec.rb`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: StockMovement + weighted-average cost recompute"
```

---

## Task 14: Party opening balance (posts to GL) + derived balance

**Files:**
- Modify: `app/models/party.rb`
- Test: `spec/models/party_spec.rb`

- [ ] **Step 1: Write failing spec**
Test `party.record_opening_balance!` posts a balanced opening journal entry tagged with the party against the correct control account: customer with opening Rs X → Dr Accounts Receivable (party) / Cr Opening Balance Equity; supplier → Dr Opening Balance Equity / Cr Accounts Payable (party). Test `party.balance` is **derived** from journal lines (Σ over its A/R or A/P control lines), equals the opening balance, and that no opening entry is posted when `opening_balance` is zero. Re-running `record_opening_balance!` does not double-post (idempotent).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/models/party_spec.rb -e opening`
Expected: FAIL.

- [ ] **Step 3: Implement opening balance + derived balance**
`Party#record_opening_balance!` uses `JournalEntry.post!` with `source: self`; guard against re-posting by checking for an existing opening entry sourced to the party. `Party#balance` derives from `JournalLine` filtered by party + control account. Call `record_opening_balance!` after create (model callback or explicit, guarded & idempotent). Log via `Auditable`.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/models/party_spec.rb`
Expected: PASS; books still balance (`expect_books_balanced`).

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: party opening balances post to GL; balance derived from ledger"
```

---

## Task 15: Branded app shell — layout, nav ViewComponents, role-based menu, placeholder screens

**Files:**
- Create: `app/assets/stylesheets/marshmallow.css` (ported mockup CSS), `app/views/layouts/application.html.erb`, `app/components/app_layout/sidebar_component.{rb,html.erb}`, `app/components/app_layout/topbar_component.{rb,html.erb}`, placeholder controllers + views for each module, routes
- Test: `spec/components/app_layout/sidebar_component_spec.rb`, `spec/requests/*` for each module's index

- [ ] **Step 1: Write failing component + request specs**
- `SidebarComponent` spec: rendered for an **owner** shows all nav groups (Dashboard, Sales, Inventory, Production, Customers & Suppliers, Payments, Reports); rendered for a **sales** user shows ONLY Sales & Invoicing + Customers + Finished-goods (hides owner-only/finance items) — mirrors the mockup `applyRole`/`owner-only`/`finance-only` classes.
- Request specs: each module index (`dashboard`, `sales`, `inventory`, `production`, `parties`, `payments`, `reports`) returns 200 for owner; sales gets 200 only on its permitted screens and is redirected/forbidden on the rest (assert via Pundit-authorized happy paths; the deny rules are covered in policy specs Task 17).

- [ ] **Step 2: Run test to verify it fails**
Run: `bundle exec rspec spec/components spec/requests`
Expected: FAIL.

- [ ] **Step 3: Implement shell + ported CSS + routes + thin controllers**
Port the mockup's CSS into `marshmallow.css` (navy/yellow vars, sidebar, topbar, cards, tables, pills) and reference it via Propshaft in the layout; include the brand SVG. Build `SidebarComponent`/`TopbarComponent` (presentation logic — visibility per role — lives in the component, per `superpowers:rails-view-conventions`). Add routes + thin controllers for each module index, each calling `authorize`; views are empty branded placeholders ("Coming soon" panel). Per controller conventions every action authorizes.

- [ ] **Step 4: Run test to verify it passes**
Run: `bundle exec rspec spec/components spec/requests`
Expected: PASS.

- [ ] **Step 5: Commit**
```bash
git add -A
git commit -m "feat: branded app shell with role-aware nav and placeholder module screens"
```

---

## Task 16: Stimulus controllers — searchable dropdown + modal (ported)

**Files:**
- Create: `app/javascript/controllers/searchable_dropdown_controller.js`, `app/javascript/controllers/modal_controller.js`
- Modify: importmap pins / controllers index
- Test: covered by a system spec interaction in Task 17 (thin DOM controllers; no business logic per `superpowers:rails-stimulus-conventions`)

- [ ] **Step 1: Implement searchable dropdown controller**
Port the mockup's `enhanceSearchable` behavior into a Stimulus controller: type-to-filter over `<option>`s, keyboard/click select, cleanup in `disconnect()`. DOM-only; no data transformation.

- [ ] **Step 2: Implement modal controller**
Port the mockup's open/close modal behavior (open by target, close on overlay click / Escape / close button) into a Stimulus controller with `disconnect()` cleanup. Turbo-first: forms inside submit via Turbo, no fetch.

- [ ] **Step 3: Verify controllers register**
Run: `bin/rails runner 'nil'` boots; load a page with a searchable dropdown in dev and confirm no JS console errors (manual/dev check). Defer full interaction assertion to the Task 17 system spec.

- [ ] **Step 4: Commit**
```bash
git add -A
git commit -m "feat: searchable-dropdown and modal Stimulus controllers (ported from mockup)"
```

---

## Task 17: Policy specs, seeds (users + size chart), end-to-end system spec, DoD verification

**Files:**
- Create: `app/policies/*_policy.rb` for each module resource, `spec/policies/*_spec.rb`, `spec/system/login_and_navigation_spec.rb`
- Modify: `db/seeds.rb` (demo owner + sales users; full size chart 12–28)
- Test: the above

- [ ] **Step 1: Write failing policy specs**
For each module/resource, policy specs (auth tests belong here per testing conventions): owner may access all; sales may access Sales/Customers/Finished-goods index/show and `create` sales/customers, but **not** edit/void and **not** inventory-cost/production/payments/reports. Implement the per-resource policies (thin, WHO-only) until green.

- [ ] **Step 2: Implement seeds for users + size chart**
In `db/seeds.rb`: idempotently create an `owner` and a `sales` demo user (find_or_create_by username) and seed the **full Marshmallow Kidz size chart** (sizes 12–28 with age ranges + measurements from spec §4.2) via an idempotent `SizeChart.seed!`. Run `bin/rails db:seed` and assert counts in a spec.

- [ ] **Step 3: Write failing end-to-end system spec**
`spec/system/login_and_navigation_spec.rb` (drives the real UI via Capybara): visit root → log in as owner via the form → see all nav items → log out. Log in as sales → see only permitted nav, and confirm an owner-only link is absent. Use `fill_in`/`click_button`/`click_link` (never direct model calls); use `accept_confirm` where dialogs appear.

- [ ] **Step 4: Run the full suite + lint**
Run:
```bash
bin/rails db:reset db:seed
bundle exec rspec
bin/rubocop
```
Expected: ALL specs PASS (incl. trial-balance invariant); linter clean.

- [ ] **Step 5: Verify Phase A Definition of Done**
Confirm (spec §A.9): logged-in branded app; owner/sales roles enforced (UI + Pundit); chart of accounts seeded & balancing; can create/list parties, products, sizes, sets; stock-movement + journal + audit plumbing proven by tests; module screens routed; green RSpec + clean linter.

- [ ] **Step 6: Commit**
```bash
git add -A
git commit -m "feat: role policies, demo+size-chart seeds, end-to-end login/nav system spec (Phase A complete)"
```

---

## Notes for the executor

- **Migration ordering (party FKs deferred):** `parties` is created in Task 11, but two tables reference it earlier — `accounts` (Task 5) and `journal_lines` (Task 6). Both declare the `party` column/index early **without** a FK constraint; the constraints (`add_reference :accounts, :party, foreign_key: true` and `add_foreign_key :journal_lines, :parties`) are added in Task 11 after `parties` exists. Never put `foreign_key: true` on a `party` reference before Task 11.
- **Domain logic in models:** posting (`JournalEntry.post!`/`reverse!`), variant find-or-create, weighted-average recompute, and party opening balance all live as model methods — not controllers, not standalone services — per `superpowers:rails-model-conventions`.
- **Books always balance:** reuse `expect_books_balanced` (Task 8) in any spec that posts entries.
- **No business flows yet:** Phase A intentionally ships empty module screens. Purchases/production/sales/payments/reports arrive in Phases B–G (each its own spec → plan).
- **Auth tests only in policy/specs**, request specs use authorized users, system specs drive the UI — per `superpowers:rails-testing-conventions`.
