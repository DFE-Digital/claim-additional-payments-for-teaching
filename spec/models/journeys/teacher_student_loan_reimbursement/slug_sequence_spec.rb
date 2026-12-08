require "rails_helper"

RSpec.describe Journeys::TeacherStudentLoanReimbursement::SlugSequence do
  before { create(:journey_configuration, :student_loans) }

  subject(:slugs) { described_class.new(journey_session).slugs }

  let(:journey_session) { create(:student_loans_session, answers: answers) }

  let(:answers) { {} }

  let(:eligible_qts) do
    {qts: {holdsFrom: "#{Policies::StudentLoans::POLICY_END_YEAR.start_year}-09-01"}}
  end

  describe "qualifications check" do
    context "when TRS data has not been fetched" do
      let(:answers) { {trs_data_fetched_at: nil} }

      it "waits for the TRS data straight after sign in" do
        expect(slugs.first(2)).to eq(["sign-in", "qualifications-check"])
      end
    end

    context "when TRS data has been fetched" do
      let(:answers) { {trs_data_fetched_at: Time.current} }

      it { is_expected.not_to include("qualifications-check") }
    end
  end

  describe "national insurance number" do
    context "when Teacher Auth did not supply one" do
      let(:answers) { {teacher_auth_national_insurance_number: nil} }

      it "asks for it straight after checking qualifications" do
        expect(slugs.index("national-insurance-number")).to eq(
          slugs.index("qualifications-check") + 1
        )
      end

      it { is_expected.not_to include("confirm-national-insurance-number") }
    end

    context "when Teacher Auth supplied one" do
      let(:answers) { {teacher_auth_national_insurance_number: "AB123456C"} }

      it "asks to confirm it straight after checking qualifications" do
        expect(slugs.index("confirm-national-insurance-number")).to eq(
          slugs.index("qualifications-check") + 1
        )
      end

      it { is_expected.not_to include("national-insurance-number") }
    end
  end

  describe "qualification details" do
    context "when TRS returned a QTS award date" do
      let(:answers) { {dqt_teacher_status: eligible_qts} }

      it { is_expected.to include("qualification-details") }
    end

    context "when TRS returned no QTS award date" do
      let(:answers) { {dqt_teacher_status: {}} }

      it { is_expected.not_to include("qualification-details") }
      it { is_expected.to include("qts-year") }
    end

    context "when the claimant confirmed their qualification details" do
      let(:answers) do
        {dqt_teacher_status: eligible_qts, qualifications_details_check: true}
      end

      it { is_expected.not_to include("qts-year") }
    end

    context "when the claimant said their qualification details are wrong" do
      let(:answers) do
        {dqt_teacher_status: eligible_qts, qualifications_details_check: false}
      end

      it { is_expected.to include("qts-year") }
    end
  end

  describe "current school" do
    context "when the claimant still works at the school they claim for" do
      let(:answers) { {employment_status: :claim_school} }

      it { is_expected.not_to include("current-school") }
    end
  end

  describe "email" do
    context "when Teacher Auth supplied an email address" do
      let(:answers) { {teacher_auth_email: "test@example.com"} }

      it { is_expected.to include("select-email") }
    end

    context "when Teacher Auth did not supply an email address" do
      let(:answers) { {teacher_auth_email: nil} }

      it { is_expected.not_to include("select-email") }
    end
  end

  describe "mobile number" do
    context "when the claimant does not want to provide a mobile number" do
      let(:answers) { {provide_mobile_number: false} }

      it { is_expected.not_to include("mobile-number", "mobile-verification") }
    end

    context "when the claimant wants to provide a mobile number" do
      let(:answers) { {provide_mobile_number: true} }

      it { is_expected.to include("mobile-number", "mobile-verification") }
    end
  end
end
