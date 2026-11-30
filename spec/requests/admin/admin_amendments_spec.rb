require "rails_helper"

RSpec.describe "Admin claim amendments", :with_stubbed_hmrc_client do
  let(:claim) do
    create(
      :claim,
      :submitted,
      eligibility_attributes: {
        teacher_reference_number: "1234567"
      },
      bank_sort_code: "010203",
      date_of_birth: 25.years.ago.to_date
    )
  end

  context "when signed in as a service admin" do
    before { @signed_in_user = sign_in_as_service_admin }

    describe "admin/amendments#index" do
      let(:claim) { create(:claim, :submitted, eligibility_attributes: {teacher_reference_number: "1234567"}) }
      let!(:amendment) { create(:amendment, claim: claim, notes: "Made a change", claim_changes: {"teacher_reference_number" => ["7654321", "1234567"]}) }

      it "list the amendments on a claim" do
        get admin_claim_amendments_path(claim)

        expect(response.body).to include("changed from 7654321 to 1234567")
        expect(response.body).to include("Made a change")
      end
    end

    describe "admin_amendments#create" do
      it "creates an amendment and updates the claim" do
        old_date_of_birth = claim.date_of_birth
        new_date_of_birth = 30.years.ago.to_date

        request_params = {
          amendment: {
            email_address: claim.email_address,
            mobile_number: claim.mobile_number,
            teacher_reference_number: "7654321",
            national_insurance_number: claim.national_insurance_number,
            bank_sort_code: "111213",
            bank_account_number: claim.bank_account_number,
            student_loan_plan: claim.student_loan_plan,
            award_amount: claim.award_amount,
            "date_of_birth(3i)": new_date_of_birth.day,
            "date_of_birth(2i)": new_date_of_birth.month,
            "date_of_birth(1i)": new_date_of_birth.year,
            address_line_1: claim.address_line_1,
            address_line_2: claim.address_line_2,
            address_line_3: claim.address_line_3,
            address_line_4: claim.address_line_4,
            postcode: claim.postcode,
            notes: "Claimant made a typo"
          }
        }

        expect {
          post admin_claim_amendments_url(claim, request_params)
        }.to change { claim.reload.amendments.size }.by(1)

        expect(response).to redirect_to(admin_claim_tasks_url(claim))

        amendment = claim.amendments.last
        expect(amendment.claim_changes).to eq({
          "teacher_reference_number" => ["1234567", "7654321"],
          "bank_sort_code" => ["010203", "111213"],
          "date_of_birth" => [old_date_of_birth, new_date_of_birth]
        })
        expect(amendment.claim_changes).to be_a(Hash)
        expect(amendment.notes).to eq("Claimant made a typo")
        expect(amendment.created_by).to eq(@signed_in_user)

        expect(claim.eligibility.teacher_reference_number).to eq("7654321")
        expect(claim.bank_sort_code).to eq("111213")
        expect(claim.date_of_birth).to eq(new_date_of_birth)
      end

      it "saves the normalised value in the amendment when updating bank sort code" do
        request_params = {
          amendment: {
            teacher_reference_number: claim.eligibility.teacher_reference_number,
            national_insurance_number: claim.national_insurance_number,
            email_address: claim.email_address,
            mobile_number: claim.mobile_number,
            bank_sort_code: "11 12 13",
            bank_account_number: claim.bank_account_number,
            student_loan_plan: claim.student_loan_plan,
            award_amount: claim.award_amount,
            "date_of_birth(3i)": claim.date_of_birth.day,
            "date_of_birth(2i)": claim.date_of_birth.month,
            "date_of_birth(1i)": claim.date_of_birth.year,
            address_line_1: claim.address_line_1,
            address_line_2: claim.address_line_2,
            address_line_3: claim.address_line_3,
            address_line_4: claim.address_line_4,
            postcode: claim.postcode,
            notes: "Claimant made a typo"
          }
        }

        post admin_claim_amendments_url(claim, request_params)

        expect(response).to redirect_to(admin_claim_tasks_url(claim))

        expect(claim.reload.amendments.last.claim_changes).to eq({"bank_sort_code" => ["010203", "111213"]})
        expect(claim.bank_sort_code).to eq("111213")
      end

      it "doesn't record a change when changing a value from nil to an empty string" do
        claim.update!(address_line_4: nil)

        request_params = {
          amendment: {
            teacher_reference_number: claim.eligibility.teacher_reference_number,
            national_insurance_number: claim.national_insurance_number,
            email_address: claim.email_address,
            mobile_number: claim.mobile_number,
            bank_sort_code: "111213",
            bank_account_number: claim.bank_account_number,
            student_loan_plan: claim.student_loan_plan,
            award_amount: claim.award_amount,
            "date_of_birth(3i)": claim.date_of_birth.day,
            "date_of_birth(2i)": claim.date_of_birth.month,
            "date_of_birth(1i)": claim.date_of_birth.year,
            address_line_1: claim.address_line_1,
            address_line_2: claim.address_line_2,
            address_line_3: claim.address_line_3,
            address_line_4: "",
            postcode: claim.postcode,
            notes: "Claimant made a typo"
          }
        }

        post admin_claim_amendments_url(claim, request_params)

        expect(response).to redirect_to(admin_claim_tasks_url(claim))
        expect(claim.reload.amendments.last.claim_changes).to eq({"bank_sort_code" => ["010203", "111213"]})
      end

      it "displays a validation error and does not update the claim or create an amendment when invalid values are entered" do
        request_params = {
          amendment: {
            teacher_reference_number: "654321",
            national_insurance_number: claim.national_insurance_number,
            email_address: claim.email_address,
            mobile_number: claim.mobile_number,
            bank_sort_code: "111213",
            bank_account_number: "",
            student_loan_plan: claim.student_loan_plan,
            award_amount: claim.award_amount,
            "date_of_birth(3i)": claim.date_of_birth.day,
            "date_of_birth(2i)": claim.date_of_birth.month,
            "date_of_birth(1i)": claim.date_of_birth.year,
            address_line_1: claim.address_line_1,
            address_line_2: claim.address_line_2,
            address_line_3: claim.address_line_3,
            address_line_4: "",
            postcode: claim.postcode,
            notes: "Claimant made a typo"
          }
        }

        expect {
          post admin_claim_amendments_url(claim, request_params)
        }.not_to change { [claim.eligibility.reload.teacher_reference_number, claim.amendments.size] }

        expect(response).to have_http_status(:ok)

        expect(response.body).to include("Teacher reference number must be 7 digits")
        expect(response.body).to include("Enter an account number")
      end

      it "displays an error message and does not create an amendment when none of the claim’s values are changed" do
        request_params = {
          amendment: {
            teacher_reference_number: claim.eligibility.teacher_reference_number,
            national_insurance_number: claim.national_insurance_number,
            email_address: claim.email_address,
            mobile_number: claim.mobile_number,
            bank_sort_code: claim.bank_sort_code,
            bank_account_number: claim.bank_account_number,
            student_loan_plan: claim.student_loan_plan,
            award_amount: claim.award_amount,
            "date_of_birth(3i)": claim.date_of_birth.day,
            "date_of_birth(2i)": claim.date_of_birth.month,
            "date_of_birth(1i)": claim.date_of_birth.year,
            address_line_1: claim.address_line_1,
            address_line_2: claim.address_line_2,
            address_line_3: claim.address_line_3,
            address_line_4: claim.address_line_4,
            postcode: claim.postcode,
            notes: "Claimant made a typo"
          }
        }

        expect {
          post admin_claim_amendments_url(claim, request_params)
        }.not_to change { [claim.eligibility.reload.teacher_reference_number, claim.amendments.size] }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("To amend the claim you must change at least one value")
      end

      it "does not create an amendment or update the claim when attempting to modify an attribute that isn't in the allowed list" do
        original_counts = [claim.reference, claim.amendments.size]

        post admin_claim_amendments_url(claim, amendment: {claim: {reference: "REF12345"},
                                                           notes: "Claimant made a typo"})

        expect([claim.reference, claim.amendments.size]).to eq(original_counts)
      end

      context "when the claim is not amendable" do
        let(:payment) { create(:payment, :with_figures) }
        let(:claim) { create(:claim, :approved, payments: [payment]) }

        it "shows an error" do
          post admin_claim_amendments_url(claim, amendment: {claim: {eligibility_attributes: {teacher_reference_number: claim.eligibility.teacher_reference_number}},
                                                             notes: "Claimant made a typo"})
          expect(response.body).to include("This claim cannot be amended.")
        end
      end
    end
  end

  context "when signed in as service operator" do
    before { @signed_in_user = sign_in_as_service_operator }

    describe "#admin/amendments#create" do
      it "cannot update any banking fields" do
        request_params = {
          amendment: {
            banking_name: "new_name",
            bank_sort_code: "111213",
            bank_account_number: "77777777",
            notes: "Claimant made a typo"
          }
        }

        expect {
          post admin_claim_amendments_url(claim, request_params)
        }.not_to change { claim.reload.amendments.size }

        expect(response.body).to include "To amend the claim you must change at least one value"
      end
    end
  end

  context "when the admin_permissions feature flag is enabled" do
    let(:admin) { create(:dfe_signin_user, :service_admin) }

    before do
      FeatureFlag.enable!(:admin_permissions)
      sign_in_with_admin(admin)
    end

    def grant(permission)
      create(:admin_permissions_grant, user: admin, permission: permission)
    end

    context "when the user has no grants" do
      it "does not allow viewing or making amendments" do
        get admin_claim_amendments_path(claim)
        expect(response).to have_http_status(:forbidden)

        get new_admin_claim_amendment_path(claim)
        expect(response).to have_http_status(:forbidden)

        expect {
          post admin_claim_amendments_path(claim),
            params: {amendment: {email_address: "new@example.com"}}
        }.not_to change { claim.reload.amendments.size }
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "when the user has been granted admin.read" do
      before { grant("admin.read") }

      it "allows viewing but not making amendments" do
        get admin_claim_amendments_path(claim)
        expect(response).to have_http_status(:ok)

        get new_admin_claim_amendment_path(claim)
        expect(response).to have_http_status(:forbidden)

        expect {
          post admin_claim_amendments_path(claim),
            params: {amendment: {email_address: "new@example.com"}}
        }.not_to change { claim.reload.amendments.size }
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "when the user has been granted admin.write" do
      before { grant("admin.write") }

      it "allows amending fields other than bank details" do
        get new_admin_claim_amendment_path(claim)
        expect(response).to have_http_status(:ok)

        expect {
          post admin_claim_amendments_path(claim),
            params: {
              amendment: {
                email_address: "new@example.com",
                notes: "Claimant made a typo"
              }
            }
        }.to change { claim.reload.amendments.size }.by(1)

        expect(response).to redirect_to(admin_claim_tasks_url(claim))
        expect(claim.email_address).to eq("new@example.com")
      end

      it "does not allow amending bank details" do
        expect {
          post admin_claim_amendments_path(claim),
            params: {
              amendment: {
                bank_sort_code: "111213",
                notes: "Claimant made a typo"
              }
            }
        }.not_to change { claim.reload.amendments.size }

        expect(claim.bank_sort_code).to eq("010203")
      end
    end

    context "when the user has admin.write and bank_account_details.write" do
      before do
        grant("admin.write")
        grant("bank_account_details.write")
      end

      it "allows amending bank details" do
        expect {
          post admin_claim_amendments_path(claim),
            params: {
              amendment: {
                bank_sort_code: "111213",
                notes: "Claimant made a typo"
              }
            }
        }.to change { claim.reload.amendments.size }.by(1)

        expect(claim.bank_sort_code).to eq("111213")
      end
    end
  end
end
