# ChartOfAccounts is a data seeder module — not an ActiveRecord model.
#
# It defines the standard chart of accounts for Marshmallow Kidz and exposes
# a single idempotent class method, `seed!`, which can be called repeatedly
# without creating duplicate records.
#
# Account codes follow a simple band convention:
#   1xxx — Assets
#   2xxx — Liabilities
#   3xxx — Equity
#   4xxx — Income
#   5xxx — Expenses
#
# NOTE: "Partner Capital" (3200) and "Partner Drawings" (3300) are placeholder
# equity accounts. Per-individual-partner accounts (e.g. "Alice – Capital") will
# be configured in a later phase when the Partner model is introduced.
module ChartOfAccounts
  ACCOUNTS = [
    # --- Assets (1xxx) ---
    { code: "1100", name: "Cash in Hand",              account_type: :asset },
    { code: "1110", name: "Bank",                      account_type: :asset },
    { code: "1200", name: "Inventory – Raw Material",  account_type: :asset },
    { code: "1210", name: "Inventory – WIP",           account_type: :asset },
    { code: "1220", name: "Inventory – Finished Goods", account_type: :asset },
    { code: "1230", name: "Inventory – Consumables",    account_type: :asset },
    { code: "1300", name: "Accounts Receivable",       account_type: :asset },

    # --- Liabilities (2xxx) ---
    { code: "2100", name: "Accounts Payable",          account_type: :liability },

    # --- Equity (3xxx) ---
    { code: "3100", name: "Opening Balance Equity",    account_type: :equity },
    # Placeholders — per-partner accounts added in a later phase
    { code: "3200", name: "Partner Capital",           account_type: :equity },
    { code: "3300", name: "Partner Drawings",          account_type: :equity },

    # --- Income (4xxx) ---
    { code: "4100", name: "Sales",                     account_type: :income },

    # --- Expenses (5xxx) ---
    { code: "5100", name: "Cost of Goods Sold (COGS)", account_type: :expense },
    { code: "5200", name: "Wages",                     account_type: :expense },
    { code: "5300", name: "Job-work",                  account_type: :expense },
    { code: "5400", name: "Donations & Charity",       account_type: :expense }
  ].freeze

  # Idempotently creates (or finds existing) standard accounts.
  # Keyed on `code` (unique DB index), so re-running is safe in all environments.
  def self.seed!
    ACCOUNTS.each do |attrs|
      Account.find_or_create_by!(code: attrs[:code]) do |account|
        account.name         = attrs[:name]
        account.account_type = attrs[:account_type]
      end
    end
  end

  # Control-account lookup helpers — used by Party to avoid hardcoding codes.
  def self.accounts_receivable    = Account.find_by!(code: "1300")
  def self.accounts_payable       = Account.find_by!(code: "2100")
  def self.opening_balance_equity = Account.find_by!(code: "3100")
  def self.inventory_raw          = Account.find_by!(code: "1200")
  def self.inventory_consumables  = Account.find_by!(code: "1230")
  def self.inventory_finished     = Account.find_by!(code: "1220")
  def self.cash                   = Account.find_by!(code: "1100")
  def self.bank                   = Account.find_by!(code: "1110")
end
