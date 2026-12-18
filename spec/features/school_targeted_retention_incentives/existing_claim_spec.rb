require "rails_helper"

RSpec.describe "new STRI journey", feature_flag: [:new_stri] do
  let(:existing_ol_uid) do
    "urn:fdc:gov.uk:2022:#{SecureRandom.base64(30)}"
  end

  let!(:existing_claim) do
    create(
      :claim,
      :submitted,
      policy: Policies::TargetedRetentionIncentivePayments,
      onelogin_uid: existing_ol_uid
    )
  end

  before do
    create(:journey_configuration, :targeted_retention_incentive_payments)

    OmniAuth.config.mock_auth[:teacher_school] = OmniAuth::AuthHash.new({
      provider: "teacher_school",
      extra: {
        raw_info: {
          sub: existing_ol_uid,
          trn: "1234567",
          email: "john.doe@example.com",
          verified_name: ["John", "Doe"],
          verified_date_of_birth: "1970-12-13"
        }
      }
    })
  end

  let(:school) do
    create(
      :school,
      :targeted_retention_incentive_payments_eligible
    )
  end

  scenario "happy path" do
    visit landing_page_path(Journeys::SchoolTargetedRetentionIncentivePayments.routing_name)
    expect(page).to have_text "Use this service to find out if you can get an early career teacher payment."
    click_link "Start now"

    expect(page).to have_text "Search by name or postcode"
    fill_in "What school do you teach at?", with: school.name
    click_button "Continue"

    expect(page).to have_text "Select your school from the search results."
    choose school.name
    click_button "Continue"

    expect(page).to have_text "Do you spend at least half of your contracted"
    choose "Yes"
    click_button "Continue"

    expect(page).to have_text "Check if you’re eligible"
    choose "Yes"
    click_button "Confirm and continue"

    expect(page).to have_text "You will need to sign in to your GOV.UK One Login account to apply"
    click_button "Continue"

    expect(page).to have_text "Your One Login account already has a claim"
    click_button "View claim submissions"

    expect(page).to have_text "Your claims"
  end
end
