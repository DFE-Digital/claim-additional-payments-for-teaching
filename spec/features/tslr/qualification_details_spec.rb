require "rails_helper"

RSpec.feature "TSLR journey qualification details from TRS" do
  include StudentLoansHelper

  let!(:journey_configuration) do
    create(:journey_configuration, :student_loans)
  end
  let!(:school) { create(:school, :student_loans_eligible) }
  let(:eligible_itt_year) { Policies::StudentLoans::POLICY_END_YEAR.start_year }
  let(:academic_date) { Date.new(eligible_itt_year, 12, 1) }
  let(:itt_year) { AcademicYear.for(academic_date) }

  scenario "TRS has an eligible QTS award date" do
    start_student_loans_claim_with_teacher_auth(
      qts: {holdsFrom: academic_date.to_s}
    )

    expect(page).to have_text(
      I18n.t("questions.check_and_confirm_qualification_details")
    )
    expect(page).to have_text(I18n.t("student_loans.questions.academic_year"))
    expect(page).to have_text(itt_year.to_s)
    choose "Yes"
    click_on "Continue"

    # Claim eligibility answers are pre-filled from the TRS record
    session = Journeys::TeacherStudentLoanReimbursement::Session.last
    expect(session.answers.qts_award_year).to eq("on_or_after_cut_off_date")

    # Qualification pages are skipped
    expect(page).to have_text(claim_school_question)
    click_link "Back"

    expect(page).to have_text(
      I18n.t("questions.check_and_confirm_qualification_details")
    )
    choose "No"
    click_on "Continue"

    # Claim eligibility qualification answers are wiped
    expect(session.reload.answers.qts_award_year).to be_nil

    # Qualification pages are no longer skipped
    expect(page).to have_text(
      I18n.t("student_loans.forms.qts_year.questions.qts_award_year")
    )
  end

  scenario "TRS has no QTS record" do
    start_student_loans_claim_with_teacher_auth(qts: nil)

    expect(page).to have_text(
      I18n.t("student_loans.forms.qts_year.questions.qts_award_year")
    )
  end

  scenario "TRS has an ineligible QTS award date" do
    ineligible_date = Date.new(
      Policies::StudentLoans.first_eligible_qts_award_year.start_year - 1,
      12,
      1
    )

    start_student_loans_claim_with_teacher_auth(
      qts: {holdsFrom: ineligible_date.to_s}
    )

    expect(page).to have_text(
      I18n.t("questions.check_and_confirm_qualification_details")
    )
    choose "Yes"
    click_on "Continue"

    expect(page).to have_text("You’re not eligible for this payment")
  end

  scenario "TRS QTS record is missing the award date" do
    start_student_loans_claim_with_teacher_auth(qts: {holdsFrom: nil})

    expect(page).to have_text(
      I18n.t("student_loans.forms.qts_year.questions.qts_award_year")
    )
  end
end
