require "rails_helper"

RSpec.describe Policies::TargetedRetentionIncentivePayments::StriDqtRecord do
  let!(:journey_config) do
    create(
      :journey_configuration,
      :targeted_retention_incentive_payments
    )
  end

  subject do
    described_class.new(record)
  end

  let(:record) { Dqt::Teacher.new(trs_data) }

  describe "#qts_years_exceeded?" do
    context "when exceeded" do
      let(:trs_data) do
        {
          qts: {
            holdsFrom: "2000-01-01"
          }
        }
      end

      it "returns truthy" do
        expect(subject.qts_years_exceeded?).to be_truthy
      end
    end

    context "when within range" do
      let(:trs_data) do
        {
          qts: {
            holdsFrom: "#{Date.today.year}-01-01"
          }
        }
      end

      it "returns falsey" do
        expect(subject.qts_years_exceeded?).to be_falsey
      end
    end
  end

  describe "#qts_years_too_early?" do
    context "when too early" do
      let(:trs_data) do
        {
          qts: {
            holdsFrom: "#{Date.today.year}-#{Date.today.month}-01"
          }
        }
      end

      it "returns truthy" do
        expect(subject.qts_years_too_early?).to be_truthy
      end
    end

    context "when within range" do
      let(:trs_data) do
        {
          qts: {
            holdsFrom: "#{Date.today.year - 10}-#{Date.today.month}-01"
          }
        }
      end

      it "returns falsey" do
        expect(subject.qts_years_too_early?).to be_falsey
      end
    end
  end

  describe "#eligible_subjects" do
    let(:trs_data) do
      {
        trn: "1234567",
        routesToProfessionalStatuses: []
      }
    end

    context "when no routes" do
      it "returns empty collection" do
        expect(subject.eligible_subjects).to be_empty
      end
    end

    context "when has ineligible subject" do
      let(:trs_data) do
        {
          trn: "1234567",
          routesToProfessionalStatuses: [
            {
              status: "Holds",
              trainingSubjects: [
                reference: "wrong code",
                name: "wrong name"
              ]
            }
          ]
        }
      end

      it "returns empty collection" do
        expect(subject.eligible_subjects).to be_empty
      end
    end

    context "when eligible subjects" do
      let(:trs_data) do
        {
          trn: "1234567",
          routesToProfessionalStatuses: [
            {
              status: "Holds",
              trainingSubjects: [
                reference: "wrong code",
                name: "wrong name"
              ]
            },
            {
              status: "Training",
              trainingSubjects: [
                reference: "wrong code",
                name: "physics"
              ]
            },
            {
              status: "Holds",
              trainingSubjects: [
                reference: "wrong code",
                name: "computing"
              ]
            },
            {
              status: "Holds",
              trainingSubjects: [
                reference: "101102",
                name: "wrong name"
              ]
            }
          ]
        }
      end

      it "returns eligible subject" do
        expect(subject.eligible_subjects.size).to eql(2)
        expect(subject.eligible_subjects).to include(
          Dqt::Subject.new(name: "computing", reference: "wrong code")
        )
        expect(subject.eligible_subjects).to include(
          Dqt::Subject.new(name: "wrong name", reference: "101102")
        )
      end
    end
  end

  describe "#subject_eligible?" do
    context "when eligible by code" do
      let(:trs_data) do
        {
          routesToProfessionalStatuses: [
            {
              status: "Holds",
              trainingSubjects: [
                reference: Policies::TargetedRetentionIncentivePayments::DqtRecord::ELIGIBLE_CODES.sample,
                name: "some subject"
              ]
            }
          ]
        }
      end

      it "returns truthy" do
        expect(subject.subject_eligible?).to be_truthy
      end
    end

    context "when eligible by name" do
      let(:trs_data) do
        {
          routesToProfessionalStatuses: [
            {
              status: "Holds",
              trainingSubjects: [
                reference: "wrong code",
                name: Dqt::Matchers::TargetedRetentionIncentivePayments::ELIGIBLE_ITT_SUBJECTS.values.flatten.sample
              ]
            }
          ]
        }
      end

      it "returns truthy" do
        expect(subject.subject_eligible?).to be_truthy
      end
    end

    context "when ineligible" do
      let(:trs_data) do
        {
          routesToProfessionalStatuses: []
        }
      end

      it "returns falsey" do
        expect(subject.subject_eligible?).to be_falsey
      end
    end
  end

  describe "#eligible_degrees" do
    let(:trs_data) do
      {
        trn: "1234567"
      }
    end

    context "when no degrees" do
      it "returns empty collection" do
        expect(subject.eligible_degrees).to eql([])
      end
    end

    context "when ineligible degrees" do
      before do
        DqtHigherEducationQualification.create!(
          date_of_birth: Date.new(1970, 1, 1),
          subject_code: "XXX",
          teacher_reference_number: "1234567"
        )
      end

      it "returns empty collection" do
        expect(subject.eligible_degrees).to eql([])
      end
    end

    context "when eligible degrees" do
      let!(:degree1) do
        DqtHigherEducationQualification.create!(
          date_of_birth: Date.new(1970, 1, 1),
          subject_code: "F100",
          teacher_reference_number: "1234567"
        )
      end

      let!(:degree2) do
        DqtHigherEducationQualification.create!(
          date_of_birth: Date.new(1970, 1, 1),
          subject_code: "F111",
          teacher_reference_number: "1234567"
        )
      end

      it "returns all degrees" do
        expect(subject.eligible_degrees.size).to eql(2)
        expect(subject.eligible_degrees).to include(degree1)
        expect(subject.eligible_degrees).to include(degree2)
      end
    end
  end

  describe "#degree_eligible?" do
    context "when degree code is eligible" do
      let(:trs_data) do
        {
          trn: "1234567"
        }
      end

      before do
        create(
          :dqt_higher_education_qualification,
          teacher_reference_number: "1234567",
          subject_code: Policies::TargetedRetentionIncentivePayments::DqtRecord::ELIGIBLE_CODES.sample
        )
      end

      it "returns truthy" do
        expect(subject.degree_eligible?).to be_truthy
      end
    end

    context "when degree code is not eligible" do
      let(:trs_data) do
        {
          trn: "1234567"
        }
      end

      it "returns falsey" do
        expect(subject.degree_eligible?).to be_falsey
      end
    end
  end
end
