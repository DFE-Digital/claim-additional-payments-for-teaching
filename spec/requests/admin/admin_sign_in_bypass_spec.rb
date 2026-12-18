require "rails_helper"

RSpec.describe "Admin DfE Sign-in bypass" do
  let!(:basic_admin) do
    create(
      :dfe_signin_user,
      :service_operator,
      given_name: "Basic",
      family_name: "Permissions"
    )
  end

  let!(:full_admin) do
    create(
      :dfe_signin_user,
      :service_admin,
      given_name: "All",
      family_name: "Permissions"
    )
  end

  before do
    allow(DfeSignIn::Config.instance).to receive(:bypass?).and_return(true)
    Rails.application.reload_routes!

    %w[admin.read admin.write].each do |permission|
      create(:admin_permissions_grant, user: basic_admin, permission:)
    end

    %w[admin.read admin.write payroll.write].each do |permission|
      create(:admin_permissions_grant, user: full_admin, permission:)
    end
  end

  after do
    allow(DfeSignIn::Config.instance).to receive(:bypass?).and_call_original
    Rails.application.reload_routes!
  end

  context "when the admin_permissions feature flag is disabled" do
    it "shows the role based sign in buttons" do
      get admin_sign_in_path

      page = Capybara.string(response.body)

      expect(page).to have_button(
        "Sign in as service operator (bypass DfE Sign-in)"
      )
      expect(page).not_to have_select("Admin to sign in as")
    end
  end

  context "when the admin_permissions feature flag is enabled" do
    before { FeatureFlag.enable!(:admin_permissions) }

    it "defaults the admin select to the admin with the most permissions" do
      get admin_sign_in_path

      page = Capybara.string(response.body)

      expect(page).to have_select(
        "Admin to sign in as",
        options: ["All Permissions", "Basic Permissions"],
        selected: "All Permissions"
      )
      expect(page).not_to have_button(
        "Sign in as service operator (bypass DfE Sign-in)"
      )
    end

    it "signs in as the chosen admin with their own roles" do
      expect {
        post admin_dfe_sign_in_bypass_callback_path,
          params: {
            admin_id: basic_admin.id,
            roles: [DfeSignIn::User::SERVICE_ADMIN_DFE_SIGN_IN_ROLE_CODE]
          }
      }.not_to change(DfeSignIn::User, :count)

      expect(response).to redirect_to(admin_root_path)
      expect(session[:user_id]).to eq(basic_admin.id)
      expect(basic_admin.reload.role_codes).to eq(
        [DfeSignIn::User::SERVICE_OPERATOR_DFE_SIGN_IN_ROLE_CODE]
      )

      get admin_claims_path
      expect(response).to have_http_status(:ok)

      get new_admin_payroll_run_path
      expect(response).to have_http_status(:forbidden)
    end
  end
end
