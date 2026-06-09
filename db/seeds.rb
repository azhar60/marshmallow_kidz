# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).

# ── Chart of Accounts ────────────────────────────────────────────────────────
ChartOfAccounts.seed!

# ── Branding Consumables (Cards / Labels / Tags) ──────────────────────────────
# Three consumable stock items whose weighted-average unit costs drive the
# per-garment branding cost. Quantities/costs accrue via consumable purchases.
Consumables.seed!

# ── Standard Size Chart ───────────────────────────────────────────────────────
# Seeds the 9 Marshmallow Kidz kids sizes (even numbers 12–28).
# Measurement placeholders are included; replace with client's official chart
# during production setup (spec §7 Assumptions).
SizeChart.seed!

# ── Demo Users ────────────────────────────────────────────────────────────────
# Two convenience accounts (owner + sales) for development / demo environments.
DemoUsers.seed!
