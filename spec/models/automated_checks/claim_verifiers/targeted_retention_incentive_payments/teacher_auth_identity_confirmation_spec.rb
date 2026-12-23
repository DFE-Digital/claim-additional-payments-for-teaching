require "rails_helper"

RSpec.describe(
  AutomatedChecks::ClaimVerifiers::TargetedRetentionIncentivePayments::
    TeacherAuthIdentityConfirmation
) do
  describe "#perform" do
    let(:claim) do
      create(
        :claim,
        policy: Policies::TargetedRetentionIncentivePayments,
        academic_year: AcademicYear.new(2026),
        national_insurance_number: claimant_national_insurance_number,
        dqt_teacher_status: dqt_teacher_status
      )
    end

    let(:claimant_national_insurance_number) { "AB123456C" }

    let(:alerts) { [] }

    let(:dqt_teacher_status) do
      {
        "nationalInsuranceNumber" => trs_national_insurance_number,
        "alerts" => alerts
      }
    end

    let(:trs_national_insurance_number) { "AB123456C" }

    let(:task) { claim.tasks.teacher_auth_identity_confirmation.sole }

    let(:notes) { claim.notes.by_label("teacher_auth_identity_confirmation") }

    before { described_class.new(claim: claim).perform }

    context "when the national insurance number matches" do
      it "doesn't create any notes" do
        expect(notes).to be_empty
      end

      it "passes the task" do
        expect(task.passed).to eq true
        expect(task.claim_verifier_match).to eq "all"
        expect(task.manual).to be false
      end
    end

    context "when the national insurance number differs in format only" do
      let(:trs_national_insurance_number) { "ab 12 34 56 c" }

      it "passes the task" do
        expect(task.passed).to eq true
        expect(notes).to be_empty
      end
    end

    context "when the national insurance number doesn't match" do
      let(:claimant_national_insurance_number) { "AA111111C" }

      it "adds a note to the claim" do
        note = notes.where(
          "body ILIKE ?", "%National insurance number not matched%"
        ).sole

        expect(note.body).to include("AA111111C")
        expect(note.body).to include("AB123456C")
      end

      it "doesn't pass the task" do
        expect(task.passed).to eq nil
        expect(task.claim_verifier_match).to eq "any"
        expect(task.manual).to be false
      end
    end

    context "when TRS has no national insurance number" do
      let(:trs_national_insurance_number) { nil }

      it "adds a note to the claim" do
        note = notes.where(
          "body ILIKE ?", "%National insurance number not matched%"
        ).sole

        expect(note.body).to include("AB123456C")
      end

      it "doesn't pass the task" do
        expect(task.passed).to eq nil
        expect(task.claim_verifier_match).to eq "any"
        expect(task.manual).to be false
      end
    end

    context "when the teacher has an active alert" do
      let(:alerts) { [{"startDate" => "2026-02-03", "endDate" => nil}] }

      it "adds an important note to the claim" do
        note = notes.where("body ILIKE ?", "%active alert%").sole

        expect(note).to be_important
      end

      it "doesn't pass the task" do
        expect(task.passed).to eq nil
        expect(task.manual).to be false
      end
    end

    context "when the task already exists" do
      it "doesn't create another task" do
        expect { described_class.new(claim: claim).perform }.not_to(
          change { claim.tasks.count }
        )
      end
    end
  end
end
