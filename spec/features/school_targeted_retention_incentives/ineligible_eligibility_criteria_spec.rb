require "rails_helper"

RSpec.describe "new STRI journey", feature_flag: [:new_stri] do
  before do
    create(:journey_configuration, :targeted_retention_incentive_payments)
  end

  let(:school) do
    create(
      :school,
      :targeted_retention_incentive_payments_eligible
    )
  end

  scenario "when eligibility criteria not met" do
    visit landing_page_path(
      Journeys::SchoolTargetedRetentionIncentivePayments.routing_name
    )
    click_link "Start now"

    fill_in "What school do you teach at?", with: school.name
    click_button "Continue"

    choose school.name
    click_button "Continue"

    expect(page).to have_text "Do you spend at least half of your contracted"
    choose "Yes"
    click_button "Continue"

    expect(page).to have_text "Check if you’re eligible"
    click_button "Confirm and continue"
    expect(page).to have_text "Select yes if you meet the eligibility criteria"

    choose "No"
    click_button "Confirm and continue"

    expect(page).to have_text "You are not eligible for this payment"
    expect(page).to have_text "you do not meet the eligibility criteria"
  end
end
