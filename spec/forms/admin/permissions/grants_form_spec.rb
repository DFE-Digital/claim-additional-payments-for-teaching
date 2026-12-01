require "rails_helper"

RSpec.describe Admin::Permissions::GrantsForm do
  let(:editor) { create(:dfe_signin_user, :service_admin) }
  let(:user) { create(:dfe_signin_user, :service_operator) }

  def grant(user, permission)
    create(:admin_permissions_grant, user: user, permission: permission)
  end

  describe "#users" do
    it "lists active admins other than the editor" do
      user
      deleted = create(:dfe_signin_user, :deleted)
      provider = create(:dfe_signin_user, :provider)

      users = described_class.new(editor: editor).users

      expect(users).to include(user)
      expect(users).not_to include(editor, deleted, provider)
    end
  end

  describe "#granted?" do
    it "is true only for active grants" do
      grant(user, "admin.read")
      create(
        :admin_permissions_grant,
        :revoked,
        user: user,
        permission: "admin.write"
      )

      form = described_class.new(editor: editor)

      expect(form.granted?(user, "admin.read")).to be true
      expect(form.granted?(user, "admin.write")).to be false
    end
  end

  describe "#save" do
    it "grants newly ticked permissions, recording who and when" do
      freeze_time do
        described_class
          .new(editor: editor, grants: {user.id => ["payroll.write"]})
          .save

        grant = user.permission_grants.active.sole

        expect(grant.permission).to eq("payroll.write")
        expect(grant.granted_by).to eq(editor)
        expect(grant.granted_at).to eq(Time.zone.now)
      end
    end

    it "revokes unticked permissions, keeping the row as history" do
      existing = grant(user, "payroll.write")

      freeze_time do
        described_class.new(editor: editor, grants: {user.id => []}).save

        existing.reload

        expect(existing.revoked_at).to eq(Time.zone.now)
        expect(existing.revoked_by).to eq(editor)
      end
    end

    it "revokes every permission for a listed user missing from the params" do
      grant(user, "admin.read")

      described_class.new(editor: editor, grants: {}).save

      expect(user.permission_grants.active).to be_empty
    end

    it "leaves unchanged permissions alone" do
      existing = grant(user, "admin.read")

      described_class
        .new(editor: editor, grants: {user.id => ["admin.read"]})
        .save

      expect(user.permission_grants.active.sole).to eq(existing)
    end

    it "creates a new grant when re-granting a revoked permission" do
      grant(user, "admin.read")

      described_class.new(editor: editor, grants: {user.id => []}).save
      described_class
        .new(editor: editor, grants: {user.id => ["admin.read"]})
        .save

      expect(user.permission_grants.count).to eq(2)
      expect(user.permission_grants.active.count).to eq(1)
    end

    it "ignores unknown permissions" do
      described_class
        .new(editor: editor, grants: {user.id => ["admin.read", "made.up"]})
        .save

      expect(user.permission_grants.active.pluck(:permission))
        .to eq(["admin.read"])
    end

    it "does not change the editor's own permissions" do
      grant(editor, "permissions.write")

      described_class
        .new(editor: editor, grants: {editor.id => ["admin.read"]})
        .save

      expect(editor.permission_grants.active.pluck(:permission))
        .to eq(["permissions.write"])
    end
  end
end
