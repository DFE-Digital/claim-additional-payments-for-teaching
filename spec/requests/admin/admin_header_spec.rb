require "rails_helper"

RSpec.describe "Admin header" do
  it "shows the signed out header when not signed in" do
    get admin_sign_in_path

    expect(response.body).not_to include("Sign out")
  end

  it "shows the signed in header to service operators" do
    sign_in_as_service_operator

    get admin_root_path

    expect(response.body).to include("Sign out")
  end

  context "when the admin_permissions feature flag is enabled" do
    before { FeatureFlag.enable!(:admin_permissions) }

    it "shows the signed in header to admins without the operator role" do
      admin = create(
        :dfe_signin_user,
        role_codes: [DfeSignIn::User::SERVICE_ADMIN_DFE_SIGN_IN_ROLE_CODE]
      )
      sign_in_with_admin(admin)

      get admin_root_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Sign out")
    end
  end

  describe "the permissions link" do
    let(:link) { "href=\"#{edit_admin_permissions_path}\"" }

    context "when the admin_permissions feature flag is disabled" do
      it "is hidden from service admins, even with permissions.write" do
        admin = sign_in_as_service_admin
        create(
          :admin_permissions_grant,
          user: admin,
          permission: "permissions.write"
        )

        get admin_root_path

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(link)
      end
    end

    context "when the admin_permissions feature flag is enabled" do
      let(:admin) { create(:dfe_signin_user, :service_admin) }

      before { FeatureFlag.enable!(:admin_permissions) }

      it "is hidden without permissions.write" do
        sign_in_with_admin(admin)

        get admin_root_path

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(link)
      end

      it "is shown with permissions.write" do
        create(
          :admin_permissions_grant,
          user: admin,
          permission: "permissions.write"
        )
        sign_in_with_admin(admin)

        get admin_root_path

        expect(response.body).to include(link)
      end
    end
  end
end
