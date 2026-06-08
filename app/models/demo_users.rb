# DemoUsers is a data seeder module — not an ActiveRecord model.
#
# It creates the two convenience accounts (an owner and a sales user) used in
# development / demo environments, via a single idempotent class method `seed!`.
#
# Passwords are intentionally simple; rotate before any real deployment.
# Keyed on `username` (unique DB index), so re-running is safe in all environments.
module DemoUsers
  USERS = [
    { username: "owner", password: "password123", role: :owner },
    { username: "sales", password: "password123", role: :sales }
  ].freeze

  def self.seed!
    USERS.each do |attrs|
      user = User.find_or_create_by!(username: attrs[:username]) do |u|
        u.password = attrs[:password]
        u.role     = attrs[:role]
      end
      # Reconcile the role if the record already existed (idempotent guard).
      user.update!(role: attrs[:role]) unless user.role.to_sym == attrs[:role]
    end
  end
end
