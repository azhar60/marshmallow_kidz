module Auditable
  extend ActiveSupport::Concern

  def log_audit(action:, before: {}, after: {})
    AuditLog.record!(subject: self, action: action, before: before, after: after)
  end
end
