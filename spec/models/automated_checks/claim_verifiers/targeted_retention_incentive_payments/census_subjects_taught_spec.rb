require "rails_helper"

RSpec.describe AutomatedChecks::ClaimVerifiers::TargetedRetentionIncentivePayments::CensusSubjectsTaught do
  describe "#perform" do
    let!(:journey_configuration) do
      create(
        :journey_configuration,
        :targeted_retention_incentive_payments,
        census_subjects_taught_check_threshold: 5
      )
    end

    before do
      allow(Random).to receive(:rand) { 2 }
    end

    context "when the random number is not below the configured threshold" do
      before do
        allow(Random).to receive(:rand) { 5 }
      end

      it "does not create a task" do
        claim = create(
          :claim,
          policy: Policies::TargetedRetentionIncentivePayments,
          academic_year: AcademicYear.new(2026),
          eligibility_attributes: {
            teacher_reference_number: "1234567"
          }
        )

        verifier = described_class.new(claim: claim)

        expect { verifier.perform }.not_to change(claim.tasks, :count)
        expect(claim.notes.by_label("census_subjects_taught")).to be_empty
      end
    end

    context "when the threshold has been raised above the random number" do
      before do
        allow(Random).to receive(:rand) { 50 }

        journey_configuration.update!(
          census_subjects_taught_check_threshold: 51
        )
      end

      it "creates a task" do
        claim = create(
          :claim,
          policy: Policies::TargetedRetentionIncentivePayments,
          academic_year: AcademicYear.new(2026),
          eligibility_attributes: {
            teacher_reference_number: "1234567"
          }
        )

        verifier = described_class.new(claim: claim)

        expect { verifier.perform }.to change(claim.tasks, :count).by(1)
      end
    end

    context "when the threshold is 0" do
      before do
        allow(Random).to receive(:rand) { 0 }

        journey_configuration.update!(
          census_subjects_taught_check_threshold: 0
        )
      end

      it "does not create a task" do
        claim = create(
          :claim,
          policy: Policies::TargetedRetentionIncentivePayments,
          academic_year: AcademicYear.new(2026),
          eligibility_attributes: {
            teacher_reference_number: "1234567"
          }
        )

        verifier = described_class.new(claim: claim)

        expect { verifier.perform }.not_to change(claim.tasks, :count)
      end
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
