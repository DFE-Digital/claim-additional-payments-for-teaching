require "rails_helper"

RSpec.describe AutomatedChecks::ClaimVerifiers::TargetedRetentionIncentivePayments::CensusSubjectsTaught do
  describe "#perform" do
    before do
      allow(Random).to receive(:rand) { 2 }
    end

    context "when there's no SWC records for the claimant" do
      it "creates a pending task with claim verifier match nil" do
        claim = create(
          :claim,
          policy: Policies::TargetedRetentionIncentivePayments,
          academic_year: AcademicYear.new(2026),
          eligibility_attributes: {
            teacher_reference_number: "1234567"
          }
        )

        create(
          :school_workforce_census,
          subject_description_sfr: "Chemistry",
          teacher_reference_number: "1111111"
        )

        verifier = described_class.new(claim: claim)

        expect { verifier.perform }.to change(claim.tasks, :count).by(1)

        task = claim.tasks.census_subjects_taught.sole

        expect(task.claim_verifier_match).to eq nil
        expect(task.passed).to eq nil
        expect(task.manual).to eq nil

        note = claim.notes.by_label("census_subjects_taught").sole

        expect(note.body).to eq "[School Workforce Census] - No data"
      end
    end

    context "when the SWC records for the claimant don't include an eligibile subject" do
      it "creates a pending task with claim verifier match none" do
        claim = create(
          :claim,
          policy: Policies::TargetedRetentionIncentivePayments,
          academic_year: AcademicYear.new(2026),
          eligibility_attributes: {
            teacher_reference_number: "1234567"
          }
        )

        create(
          :school_workforce_census,
          subject_description_sfr: "Karate",
          teacher_reference_number: "1234567"
        )

        verifier = described_class.new(claim: claim)

        expect { verifier.perform }.to change(claim.tasks, :count).by(1)

        task = claim.tasks.census_subjects_taught.sole

        expect(task.claim_verifier_match).to eq "none"
        expect(task.passed).to eq nil
        expect(task.manual).to eq nil

        note = claim.notes.by_label("census_subjects_taught").sole

        expect(note.body).to eq <<~NOTE
          [School Workforce Census] - Ineligible
          <pre>Subject 1: Karate</pre>
        NOTE
      end
    end

    context "when the SWC records for the claimant include an eligibile subject" do
      it "creates a passed task with claim verifier match any" do
        claim = create(
          :claim,
          policy: Policies::TargetedRetentionIncentivePayments,
          academic_year: AcademicYear.new(2026),
          eligibility_attributes: {
            teacher_reference_number: "1234567"
          }
        )

        create(
          :school_workforce_census,
          subject_description_sfr: "Archery",
          teacher_reference_number: "1234567"
        )

        create(
          :school_workforce_census,
          subject_description_sfr: "Chemistry",
          teacher_reference_number: "1234567"
        )

        verifier = described_class.new(claim: claim)

        expect { verifier.perform }.to change(claim.tasks, :count).by(1)

        task = claim.tasks.census_subjects_taught.sole

        expect(task.claim_verifier_match).to eq "any"
        expect(task.passed).to eq true
        expect(task.manual).to eq false

        note = claim.notes.by_label("census_subjects_taught").sole

        expect(note.body).to eq <<~NOTE
          [School Workforce Census] - Eligibile
          <pre>Subject 1: Archery
          Subject 2: Chemistry</pre>
        NOTE
      end
    end
  end
end
