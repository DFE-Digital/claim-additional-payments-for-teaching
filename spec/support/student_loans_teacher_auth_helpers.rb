module StudentLoansTeacherAuthHelpers
  def mock_student_loans_teacher_auth(
    trn: "1234567",
    email: "seymour.skinner@springfield-elementary.edu",
    verified_name: ["Seymour", "T", "Skinner"],
    verified_date_of_birth: "1980-01-01",
    sub: "urn:fdc:gov.uk:2022:student-loans-teacher"
  )
    OmniAuth.config.mock_auth[:teacher_student_loans] = OmniAuth::AuthHash.new(
      provider: "teacher_student_loans",
      extra: {
        raw_info: {
          sub: sub,
          trn: trn,
          email: email,
          verified_name: verified_name,
          verified_date_of_birth: verified_date_of_birth
        }
      }
    )
  end

  def stub_student_loans_trs_record(
    trn: "1234567",
    nino: "AB123456C",
    qts: nil,
    alerts: []
  )
    stub_request(:get, "#{ENV["DQT_API_URL"]}persons/#{trn}")
      .with(
        query: {include: "alerts,induction,routesToProfessionalStatuses"}
      )
      .to_return(
        status: 200,
        headers: {"Content-Type" => "application/json"},
        body: {
          trn: trn,
          nationalInsuranceNumber: nino,
          qts: qts,
          alerts: alerts
        }.to_json
      )
  end

  # Signs in from the student loans sign in page and waits for the TRS data
  # to be fetched
  def sign_in_to_student_loans_with_teacher_auth
    expect(page).to have_text("Sign in with GOV.UK One Login")

    perform_enqueued_jobs do
      click_button "Continue"
    end

    visit current_path
  end

  # Confirms the NINO from TRS, or enters one if TRS didn't have it
  def provide_student_loans_national_insurance_number(
    trs_nino:,
    entered_nino: "AB123456C"
  )
    if trs_nino.present?
      expect(page).to have_text("Is this your National Insurance number?")
      choose "Yes"
    else
      expect(page).to have_text("Enter your National Insurance number")
      fill_in "Enter your National Insurance number", with: entered_nino
    end

    click_on "Continue"
  end

  # Starts a claim, signs in with Teacher Auth and confirms the NINO from TRS,
  # or enters `entered_nino` if TRS has none. TRS has no QTS by default,
  # leaving the claimant on the QTS year question.
  def start_student_loans_claim_with_teacher_auth(
    trn: "1234567",
    nino: "AB123456C",
    entered_nino: "AB123456C",
    qts: nil,
    **auth_options
  )
    mock_student_loans_teacher_auth(trn: trn, **auth_options)
    stub_student_loans_trs_record(trn: trn, nino: nino, qts: qts)

    visit landing_page_path(
      Journeys::TeacherStudentLoanReimbursement.routing_name
    )
    click_on "Start now"

    sign_in_to_student_loans_with_teacher_auth
    provide_student_loans_national_insurance_number(
      trs_nino: nino,
      entered_nino: entered_nino
    )
  end
end
