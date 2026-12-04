require "rails_helper"

RSpec.describe "Admin claims index upload links" do
  upload_links = [
    "Upload School Workforce Census data",
    "Upload TPS data",
    "Upload DQT report",
    "Upload DQT HE Qualifications",
    "Upload SLC data",
    "Upload fraud prevention data"
  ]

  context "when the admin_permissions feature flag is disabled" do
    it "shows the upload links to service admins" do
      sign_in_as_service_admin

      get admin_claims_path

      upload_links.each do |link|
        expect(response.body).to include(link)
      end
    end

    it "hides the upload links from service operators, even with a grant" do
      operator = sign_in_as_service_operator
      create(
        :admin_permissions_grant,
        user: operator,
        permission: "service_csv_uploads.write"
      )

      get admin_claims_path

      upload_links.each do |link|
        expect(response.body).not_to include(link)
      end
    end
  end

  context "when the admin_permissions feature flag is enabled" do
    let(:admin) { create(:dfe_signin_user, :service_admin) }

    before do
      FeatureFlag.enable!(:admin_permissions)
      create(:admin_permissions_grant, user: admin, permission: "admin.read")
      sign_in_with_admin(admin)
    end

    it "hides the upload links without service_csv_uploads.write" do
      create(
        :admin_permissions_grant,
        user: admin,
        permission: "service_csv_uploads.read"
      )

      get admin_claims_path

      expect(response).to have_http_status(:ok)
      upload_links.each do |link|
        expect(response.body).not_to include(link)
      end
    end

    it "shows the upload links with service_csv_uploads.write" do
      create(
        :admin_permissions_grant,
        user: admin,
        permission: "service_csv_uploads.write"
      )

      get admin_claims_path

      upload_links.each do |link|
        expect(response.body).to include(link)
      end
    end
  end

  describe "the flagged claimants upload link" do
    before { FeatureFlag.enable!(:claimant_flagging) }

    it "is shown to service admins when the flag is off" do
      sign_in_as_service_admin

      get admin_claims_path

      expect(response.body).to include("Upload flagged claimants CSV")
    end

    it "is hidden without service_csv_uploads.write when the flag is on" do
      FeatureFlag.enable!(:admin_permissions)
      admin = create(:dfe_signin_user, :service_admin)
      create(:admin_permissions_grant, user: admin, permission: "admin.read")
      sign_in_with_admin(admin)

      get admin_claims_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Upload flagged claimants CSV")
    end

    it "is shown with service_csv_uploads.write when the flag is on" do
      FeatureFlag.enable!(:admin_permissions)
      admin = create(:dfe_signin_user, :service_admin)
      create(:admin_permissions_grant, user: admin, permission: "admin.read")
      create(
        :admin_permissions_grant,
        user: admin,
        permission: "service_csv_uploads.write"
      )
      sign_in_with_admin(admin)

      get admin_claims_path

      expect(response.body).to include("Upload flagged claimants CSV")
    end
  end
end
