require "rails_helper"

RSpec.describe "Admin permissions management" do
  let!(:other_admin) do
    create(
      :dfe_signin_user,
      :service_operator,
      given_name: "Olive",
      family_name: "Operator"
    )
  end

  context "when the admin_permissions feature flag is disabled" do
    it "allows service admins to manage permissions" do
      sign_in_as_service_admin

      get edit_admin_permissions_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Olive Operator")
    end

    it "does not allow service operators to manage permissions" do
      sign_in_as_service_operator

      get edit_admin_permissions_path
      expect(response).to have_http_status(:unauthorized)

      patch admin_permissions_path,
        params: {grants: {other_admin.id => ["admin.read"]}}
      expect(response).to have_http_status(:unauthorized)
      expect(other_admin.permission_grants).to be_empty
    end
  end

  context "when the admin_permissions feature flag is enabled" do
    let(:admin) do
      create(
        :dfe_signin_user,
        :service_admin,
        given_name: "Sam",
        family_name: "Admin"
      )
    end

    before do
      FeatureFlag.enable!(:admin_permissions)
      sign_in_with_admin(admin)
    end

    def grant(user, permission)
      create(:admin_permissions_grant, user: user, permission: permission)
    end

    context "without permissions.write" do
      before do
        grant(admin, "admin.read")
        grant(admin, "admin.write")
      end

      it "does not allow managing permissions" do
        get edit_admin_permissions_path
        expect(response).to have_http_status(:forbidden)

        patch admin_permissions_path,
          params: {grants: {other_admin.id => ["admin.read"]}}
        expect(response).to have_http_status(:forbidden)
        expect(other_admin.permission_grants).to be_empty
      end
    end

    context "with permissions.write" do
      before { grant(admin, "permissions.write") }

      it "lists the other admins and their permissions, but not the editor" do
        grant(other_admin, "payroll.write")

        get edit_admin_permissions_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Olive Operator")
        expect(response.body).not_to include("Sam Admin")

        page = Capybara.string(response.body)
        expect(page).to have_checked_field(
          "grants-#{other_admin.id}-payroll-write"
        )
        expect(page).to have_unchecked_field(
          "grants-#{other_admin.id}-admin-read"
        )
      end

      it "saves the ticked permissions" do
        grant(other_admin, "payroll.write")

        patch admin_permissions_path,
          params: {grants: {other_admin.id => ["admin.read"]}}

        expect(response).to redirect_to(edit_admin_permissions_path)
        expect(other_admin.permission_grants.active.pluck(:permission))
          .to eq(["admin.read"])
      end

      it "does not let the editor change their own permissions" do
        patch admin_permissions_path,
          params: {grants: {admin.id => ["admin.read"]}}

        expect(admin.permission_grants.active.pluck(:permission))
          .to eq(["permissions.write"])
      end
    end
  end
end
