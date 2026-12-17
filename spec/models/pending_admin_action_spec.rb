require "rails_helper"

RSpec.describe PendingAdminAction, type: :model do
  let(:requester) { create(:dfe_signin_user, :service_admin) }
  let(:other_admin) { create(:dfe_signin_user, :service_admin) }
  let(:action) do
    described_class.create!(
      action_type: "run_payroll",
      title: "Run payroll",
      requested_by: requester,
      payload: {},
      proposed_changes: []
    )
  end

  def attach_test_file(action)
    action.file.attach(
      io: StringIO.new("test"),
      filename: "test.csv",
      content_type: "text/csv"
    )
  end

  describe "#update_status_for" do
    it "updates approved decisions" do
      expect(action.update_status_for("approved", other_admin)).to be(true)
      expect(action.reload.status).to eq("approved")
    end

    it "returns false and records an error for invalid decisions" do
      expect(action.update_status_for("unknown", other_admin)).to be(false)
      expect(action.errors[:base]).to include("Invalid action decision")
    end

    it "raises authorization errors" do
      expect {
        action.update_status_for("approved", requester)
      }.to raise_error(ArgumentError, "The action must be approved by a different administrator")
    end
  end

  describe "active request validation" do
    it "does not allow the same administrator to create another resource-less active request" do
      action

      duplicate = described_class.new(
        action_type: "run_payroll",
        title: "Run payroll",
        requested_by: requester,
        payload: {},
        proposed_changes: []
      )

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:base]).to include("An active request already exists for this action")
    end

    it "allows separate administrators to request the same action" do
      duplicate = described_class.new(
        action_type: "run_payroll",
        title: "Run payroll",
        requested_by: other_admin,
        payload: {},
        proposed_changes: []
      )

      expect(duplicate).to be_valid
    end
  end

  describe "#proposed_changes" do
    it "shows the old and proposed bank detail values" do
      claim = create(
        :claim,
        :submitted,
        bank_sort_code: "010203",
        bank_account_number: "47274828"
      )
      bank_action = described_class.create!(
        action_type: "amend_claim_bank_details",
        title: "Amend claim bank details",
        requested_by: requester,
        resource_id: claim.id,
        payload: {
          "claim_id" => claim.id,
          "amendment" => {
            "bank_sort_code" => "111213",
            "bank_account_number" => "47274828"
          }
        },
        proposed_changes: [
          {
            "label" => "Bank sort code",
            "old_value" => "010203",
            "new_value" => "111213"
          }
        ]
      )

      expect(bank_action.proposed_changes).to eq([
        {
          "label" => "Bank sort code",
          "old_value" => "010203",
          "new_value" => "111213"
        }
      ])
    end
  end

  describe "attached files" do
    it "purges the attached file when completed" do
      attach_test_file(action)
      blob = action.file.blob
      action.approve!(other_admin)

      perform_enqueued_jobs { action.complete! }

      expect { blob.reload }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "purges the attached file when cancelled" do
      attach_test_file(action)
      blob = action.file.blob

      perform_enqueued_jobs { action.cancel!(requester) }

      expect { blob.reload }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "purges the attached file when rejected" do
      attach_test_file(action)
      blob = action.file.blob

      perform_enqueued_jobs { action.reject!(other_admin) }

      expect { blob.reload }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "#complete!" do
    it "completes an approved action" do
      action.approve!(other_admin)

      action.complete!

      expect(action.reload.status).to eq("completed")
    end

    it "does not complete a pending action" do
      expect {
        action.complete!
      }.to raise_error(ArgumentError, "This action can no longer be completed")

      expect(action.reload.status).to eq("pending")
    end
  end

  describe "#cancel!" do
    it "allows the original requester to cancel a pending action" do
      action.cancel!(requester)

      expect(action.reload.status).to eq("cancelled")
    end

    it "allows the original requester to cancel an approved action" do
      action.approve!(other_admin)

      action.cancel!(requester)

      expect(action.reload.status).to eq("cancelled")
    end

    it "does not allow another administrator to cancel it" do
      expect {
        action.cancel!(other_admin)
      }.to raise_error(ArgumentError, "Only the original requester can cancel this action")

      expect(action.reload.status).to eq("pending")
    end

    describe "#approve!" do
      it "allows another administrator to approve" do
        action.approve!(other_admin)

        expect(action.reload).to have_attributes(
          status: "approved",
          approved_by_id: other_admin.id
        )
        expect(action.approved_at).to be_present
      end

      it "does not allow the requester to approve" do
        expect {
          action.approve!(requester)
        }.to raise_error(ArgumentError, "The action must be approved by a different administrator")

        expect(action.reload.status).to eq("pending")
      end
    end

    describe "#reject!" do
      it "allows another administrator to reject" do
        action.reject!(other_admin)

        expect(action.reload).to have_attributes(
          status: "rejected",
          approved_by_id: other_admin.id
        )
      end

      it "does not allow the requester to reject" do
        expect {
          action.reject!(requester)
        }.to raise_error(ArgumentError, "The requester cannot reject their own action")

        expect(action.reload.status).to eq("pending")
      end
    end
  end
end
