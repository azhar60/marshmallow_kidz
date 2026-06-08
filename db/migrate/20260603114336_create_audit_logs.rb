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
