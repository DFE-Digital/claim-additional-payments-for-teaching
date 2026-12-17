require "rails_helper"

RSpec.describe Dqt::Subject do
  describe "#eligible_stri_subject_by_name?" do
    context "when eligible" do
      subject do
        described_class.new(
          name: "computing",
          reference: "asd"
        )
      end

      it "returns truthy" do
        expect(subject).to be_eligible_stri_subject_by_name
      end
    end

    context "when not eligible" do
      subject do
        described_class.new(
          name: "foo",
          reference: "asd"
        )
      end

      it "returns falsey" do
        expect(subject).not_to be_eligible_stri_subject_by_name
      end
    end
  end

  describe "#eligible_stri_subject_by_code?" do
    context "when eligible" do
      subject do
        described_class.new(
          name: "foo",
          reference: "F100"
        )
      end

      it "returns truthy" do
        expect(subject).to be_eligible_stri_subject_by_code
      end
    end

    context "when not eligible" do
      subject do
        described_class.new(
          name: "foo",
          reference: "asd"
        )
      end

      it "returns falsey" do
        expect(subject).not_to be_eligible_stri_subject_by_code
      end
    end
  end
end
