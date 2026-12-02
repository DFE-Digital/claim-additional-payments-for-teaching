require "rails_helper"

RSpec.describe "Accessing a closed service" do
  before do
    create(
      :journey_configuration,
      :further_education_payments,
      :closed,
      availability_message: "This service is closed for submissions"
    )
  end

  context "without a service access link" do
    it "doesn't allow access to the start of the journey" do
      visit landing_page_path(Journeys::FurtherEducationPayments.routing_name)

      expect(page).not_to have_content("Start now")
    end

    it "doesn't allow access to pages in the journey" do
      visit claim_path(
        Journeys::FurtherEducationPayments.routing_name,
        "teaching-responsibilities"
      )

      expect(page).to have_content("This service is closed for submissions")
    end
  end

  context "with a service access link" do
    it "allows the claimant to submit a claim" do
      service_access_code = create(
        :service_access_code,
        journey: Journeys::FurtherEducationPayments
      )

      visit landing_page_path(
        Journeys::FurtherEducationPayments.routing_name,
        service_access_code: service_access_code.code
      )

      click_on "Start now"

      complete_fe_practitioner_journey

      expect(page).to have_content(
        "You applied for a further education targeted retention incentive payment"
      )

      # Check we don't permit code reused
      visit landing_page_path(
        Journeys::FurtherEducationPayments.routing_name,
        service_access_code: service_access_code.code
      )

      expect(page).not_to have_content("Start now")
    end
  end

  context "with a service access link for a different journey" do
    it "doesn't allow access to the journey" do
      service_access_code = create(
        :service_access_code,
        journey: Journeys::GetATeacherRelocationPayment
      )

      visit landing_page_path(
        Journeys::FurtherEducationPayments.routing_name,
        service_access_code: service_access_code.code
      )

      expect(page).not_to have_content("Start now")
    end
  end

  context "with invalid params" do
    it "sends the claimant back to the landing page" do
      FeatureFlag.enable!(:eytfi_journey)

      create(
        :journey_configuration,
        :early_years_teachers_financial_incentive_payments
      )

      visit claim_path(
        Journeys::EarlyYearsTeachersFinancialIncentivePayments.routing_name,
        "nursery-search",
        answers: "_removed_"
      )

      expect(page.current_path).to eq(
        "/early-years-teachers-recognition-payments/landing-page"
      )

      visit claim_path(
        Journeys::EarlyYearsTeachersFinancialIncentivePayments.routing_name,
        "nursery-search",
        answers: ["an array"]
      )

      expect(page.current_path).to eq(
        "/early-years-teachers-recognition-payments/landing-page"
      )
    end
  end

  def complete_fe_practitioner_journey
    college = create(:school, :further_education, :fe_eligible)

    expect(page).to have_content("Do you have a")
    choose "No"
    click_button "Continue"

    expect(page).to have_content("Did you apply for a")
    choose "No"
    click_button "Continue"

    # check-eligibility-intro
    expect(page).to have_content("Make a claim for a targeted retention incentive payment for further education")
    click_button "Start eligibility check"

    # teaching-responsibilities
    choose "Yes"
    click_button "Continue"

    # further-education-provision-search
    fill_in "claim[provision_search]", with: college.name
    click_button "Continue"

    # select-provision
    choose college.name
    click_button "Continue"

    # further-education-teaching-start-year
    previous_year = AcademicYear.previous.start_year
    choose "September #{previous_year - 1} to August #{previous_year}"
    click_button "Continue"

    # teaching-qualification
    choose("Yes")
    click_button "Continue"

    # contract-type
    choose("Permanent")
    click_button "Continue"

    # teaching-hours-per-week
    choose("12 or more hours per week, but fewer than 20")
    click_button "Continue"

    expect(page).to have_content("Do you spend at least half of your timetabled teaching hours teaching students on 16 to 19 study programmes, T Levels or 16 to 19 apprenticeships?")
    choose "Yes"
    click_button "Continue"

    # subjects-taught
    check("Building and construction")
    click_button "Continue"

    # building-construction-courses
    check "T Level in building services engineering for construction"
    click_button "Continue"

    # hours-teaching-eligible-subjects
    choose("Yes")
    click_button "Continue"

    # poor-performance
    within all(".govuk-fieldset")[0] do
      choose("No")
    end
    within all(".govuk-fieldset")[1] do
      choose("No")
    end
    click_button "Continue"

    # check-your-answers-part-one
    click_button "Continue"

    # eligible
    click_button "Apply now"

    sign_in_with_one_login
    idv_with_one_login

    click_button "Continue"

    expect(page).to have_content("Personal details")
    expect(page).to have_content("Enter your National Insurance number")
    fill_in "National Insurance number", with: "PX321499A " # deliberate trailing space
    click_on "Continue"

    click_button("Enter your address manually")

    # address
    fill_in "House number or name", with: "57"
    fill_in "Building and street", with: "Walthamstow Drive"
    fill_in "Town or city", with: "Derby"
    fill_in "County", with: "City of Derby"
    fill_in "Postcode", with: "DE22 4BS"
    click_on "Continue"

    # email-address
    fill_in "Email address", with: "john.doe@example.com"
    click_on "Continue"

    # email-verification
    mail = ActionMailer::Base.deliveries.last
    otp_in_mail_sent = mail.personalisation[:one_time_password]
    fill_in "claim-one-time-password-field", with: otp_in_mail_sent
    click_on "Confirm"

    # provide-mobile-number
    choose "No"
    click_on "Continue"

    # personal-bank-account
    fill_in "Name on the account", with: "Jo Bloggs"
    fill_in "Sort code", with: "123456"
    fill_in "Account number", with: "87654321"
    click_on "Continue"

    # gender
    choose "Female"
    click_on "Continue"

    # check-your-answers
    check "claim-claimant-declaration-1-field"
    click_on "Accept and send"
  end
end
