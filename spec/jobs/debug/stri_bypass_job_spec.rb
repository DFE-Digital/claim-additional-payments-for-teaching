require "rails_helper"

RSpec.describe Debug::StriBypassJob do
  let(:journey_session) do
    create(:school_targeted_retention_incentive_payments_session)
  end

  describe "#perform" do
    context "when NI given" do
      it "sets NI number" do
        expect(journey_session.answers.trs_data).to be_nil

        subject.perform(
          journey_session:,
          has_national_insurance_number: true,
          national_insurance_number: "AB123456C",
          ineligible_options: [""],
          trn: "1234567",
          qts_award_date: Date.new(AcademicYear.previous.start_year, 12, 13)
        )

        expect(journey_session.reload.answers.trs_data["nationalInsuranceNumber"]).to eql("AB123456C")
      end
    end

    context "when NI not given" do
      it "does not set NI number" do
        expect(journey_session.answers.trs_data).to be_nil

        subject.perform(
          journey_session:,
          has_national_insurance_number: false,
          national_insurance_number: "AB123456C",
          ineligible_options: [""],
          trn: "1234567",
          qts_award_date: Date.new(AcademicYear.previous.start_year, 12, 13)
        )

        expect(journey_session.reload.answers.trs_data["nationalInsuranceNumber"]).to be_blank
      end
    end

    it "sets TRN" do
      expect(journey_session.answers.trs_data).to be_nil

      subject.perform(
        journey_session:,
        has_national_insurance_number: false,
        national_insurance_number: "AB123456C",
        ineligible_options: [""],
        trn: "1234567",
        qts_award_date: Date.new(AcademicYear.previous.start_year, 12, 13)
      )

      expect(journey_session.reload.answers.trs_data["trn"]).to eql "1234567"
    end
  end
end
