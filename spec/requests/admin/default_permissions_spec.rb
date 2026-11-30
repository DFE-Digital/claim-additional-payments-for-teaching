require "rails_helper"

RSpec.describe "Admin default permissions" do
  let(:claim) { create(:claim, :submitted) }

  # An admin with DfE Sign-in access who hasn't been given any permissions.
  let(:admin) { create(:dfe_signin_user, :service_operator) }

  before { FeatureFlag.enable!(:admin_permissions) }

  def grant(permission)
    create(:admin_permissions_grant, user: admin, permission: permission)
  end

  context "when not signed in" do
    it "allows the sign in page" do
      get admin_sign_in_path

      expect(response).to have_http_status(:ok)
    end

    it "allows setting cookie preferences" do
      post accept_admin_cookies_path,
        headers: {"HTTP_REFERER" => admin_sign_in_url}

      expect(response).to redirect_to(admin_sign_in_url)
    end
  end

  context "when signed in without any permissions" do
    before { sign_in_with_admin(admin) }

    it "allows the admin home page" do
      get admin_root_path

      expect(response).to have_http_status(:ok)
    end

    it "allows the admin static pages" do
      get admin_cookies_path
      expect(response).to have_http_status(:ok)

      get admin_accessibility_statement_path
      expect(response).to have_http_status(:ok)
    end

    it "forbids pages without a declared permission" do
      get admin_claims_path

      expect(response).to have_http_status(:forbidden)
    end

    it "forbids changes without a declared permission" do
      patch admin_claim_hold_path(claim), params: {hold: {body: "test"}}

      expect(response).to have_http_status(:forbidden)
      expect(claim.reload).not_to be_held
    end
  end

  context "when signed in with admin.read" do
    before do
      grant("admin.read")
      sign_in_with_admin(admin)
    end

    it "allows GET requests without a declared permission" do
      get admin_claims_path

      expect(response).to have_http_status(:ok)
    end

    it "forbids other requests without a declared permission" do
      patch admin_claim_hold_path(claim), params: {hold: {body: "test"}}

      expect(response).to have_http_status(:forbidden)
      expect(claim.reload).not_to be_held
    end

    it "still requires declared permissions" do
      get new_admin_tps_data_upload_path

      expect(response).to have_http_status(:forbidden)
    end
  end

  context "when signed in with admin.write" do
    before do
      grant("admin.write")
      sign_in_with_admin(admin)
    end

    it "allows non-GET requests without a declared permission" do
      patch admin_claim_hold_path(claim), params: {hold: {body: "test"}}

      expect(response).to redirect_to(admin_claim_notes_path(claim))
      expect(claim.reload).to be_held
    end

    it "does not allow GET requests" do
      get admin_claims_path

      expect(response).to have_http_status(:forbidden)
    end
  end

  context "when the admin_permissions feature flag is disabled" do
    before do
      FeatureFlag.disable!(:admin_permissions)
      sign_in_with_admin(admin)
    end

    it "allows access by role alone" do
      get admin_claims_path
      expect(response).to have_http_status(:ok)

      patch admin_claim_hold_path(claim), params: {hold: {body: "test"}}
      expect(claim.reload).to be_held
    end
  end
end
