class AuditLog < ApplicationRecord
  belongs_to :subject, polymorphic: true
  belongs_to :user, optional: true

  validates :action, presence: true

  def self.record!(subject:, action:, before: {}, after: {}, user: Current.user)
    create!(
      subject: subject,
      action: action,
      before_state: before,
      after_state: after,
      user: user,
      created_at: Time.current
    )
  end
end
