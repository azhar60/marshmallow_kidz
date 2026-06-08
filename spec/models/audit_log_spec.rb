require "rails_helper"

RSpec.describe AuditLog, type: :model do
  let(:user) { create(:user) }
  let(:subject_record) { create(:user, username: "subject_user") }

  describe "associations" do
    it { is_expected.to belong_to(:subject).without_validating_presence }
    it { is_expected.to belong_to(:user).optional }
  end

  describe "AuditLog.record!" do
    it "creates a row with correct subject, user, action, and states" do
      log = AuditLog.record!(
        subject: subject_record,
        action: "updated",
        before: { username: "old_name" },
        after:  { username: "new_name" },
        user:   user
      )

      expect(log).to be_persisted
      expect(log.subject).to eq(subject_record)
      expect(log.subject_type).to eq("User")
      expect(log.subject_id).to eq(subject_record.id)
      expect(log.user).to eq(user)
      expect(log.action).to eq("updated")
      expect(log.before_state).to eq({ "username" => "old_name" })
      expect(log.after_state).to eq({ "username" => "new_name" })
      expect(log.created_at).to be_present
    end

    it "works without a user (optional)" do
      log = AuditLog.record!(
        subject: subject_record,
        action: "created",
        before: {},
        after:  { username: "new_user" }
      )

      expect(log).to be_persisted
      expect(log.user).to be_nil
    end

    it "defaults before and after to empty hash" do
      log = AuditLog.record!(subject: subject_record, action: "touched")

      expect(log.before_state).to eq({})
      expect(log.after_state).to eq({})
    end
  end

  describe "immutability (no updated_at)" do
    it "does not have an updated_at column" do
      expect(AuditLog.column_names).not_to include("updated_at")
    end

    it "has a created_at column" do
      expect(AuditLog.column_names).to include("created_at")
    end
  end
end

RSpec.describe Auditable, type: :model do
  describe "Auditable concern (via a disposable host model)" do
    before(:all) do
      ActiveRecord::Base.connection.create_table(:auditables, force: true)
      # Define the constant directly so we can clean it up in after(:all)
      Object.const_set("AuditableTestModel", Class.new(ApplicationRecord) do
        self.table_name = "auditables"
        include Auditable
      end)
    end

    after(:all) do
      Object.send(:remove_const, "AuditableTestModel") if Object.const_defined?("AuditableTestModel")
      ActiveRecord::Base.connection.drop_table(:auditables, if_exists: true)
    end

    let(:record) { AuditableTestModel.create! }

    it "creates an AuditLog for the including record as subject" do
      expect { record.log_audit(action: "updated", before: { "k" => "old" }, after: { "k" => "new" }) }
        .to change(AuditLog, :count).by(1)
      log = AuditLog.last
      expect(log.subject).to eq(record)
      expect(log.action).to eq("updated")
      expect(log.after_state).to eq({ "k" => "new" })
    end

    it "does not pollute User — User does not respond to log_audit" do
      expect(User.new).not_to respond_to(:log_audit)
    end
  end
end
