require "rails_helper"

RSpec.describe Admin::AmendmentForm, type: :model do
  let(:admin_user) { create(:dfe_signin_user) }

  describe "#date_of_birth" do
    context "when out of range ie invalid date" do
      subject do
        described_class.new(
          claim: create(:claim, :submitted),
          admin_user:,
          params: {
            "date_of_birth(1i)": "13",
            "date_of_birth(2i)": "13",
            "date_of_birth(3i)": "1970"
          }
        )
      end

      it "set date_of_birth to nil" do
        expect(subject.date_of_birth).to be_nil
      end
    end
  end

  describe "validations" do
    let(:claim) { build(:claim, :submitted) }
    let(:admin_user) do
      create(
        :dfe_signin_user,
        :service_admin,
        granted_permissions: Admin::Permissions::ALL
      )
    end
    let(:notes) { "made some changes" }

    subject do
      described_class.new(
        claim:,
        admin_user:,
        params: {
          notes:
        }
      )
    end

    it { is_expected.to validate_presence_of(:date_of_birth).with_message("Enter a date of birth") }

    it do
      is_expected.to(
        validate_presence_of(:banking_name)
        .with_message("Enter a name on the account")
      )
    end

    it "rejects values that exceed their database column limits" do
      claim = build(:claim, :submitted)
      form = described_class.new(
        claim: claim,
        admin_user: create(:dfe_signin_user),
        params: {
          notes: "made some changes",
          national_insurance_number: "A" * 10,
          address_line_1: "A" * 101,
          address_line_2: "A" * 101,
          address_line_3: "A" * 101,
          address_line_4: "A" * 101,
          postcode: "A" * 12
        }
      )

      expect(form).not_to be_valid
      expect(form.errors[:national_insurance_number]).to include(
        "National Insurance number must be 9 characters or fewer"
      )
      expect(form.errors[:address_line_1]).to include("Address lines must be 100 characters or fewer")
      expect(form.errors[:address_line_2]).to include("Address lines must be 100 characters or fewer")
      expect(form.errors[:address_line_3]).to include("Address lines must be 100 characters or fewer")
      expect(form.errors[:address_line_4]).to include("Address lines must be 100 characters or fewer")
      expect(form.errors[:postcode]).to include("Postcode must be 11 characters or fewer")
    end

    it do
      is_expected.to validate_numericality_of(:bank_sort_code)
        .is_in(100_000..999_999)
        .with_message("Sort code must be 6 digits")
    end

    it do
      is_expected.to validate_numericality_of(:bank_account_number)
        .is_in(10_000_000..99_999_999)
        .with_message("Account number must be 8 digits")
    end
  end

  describe "#save" do
    let(:claim) { create(:claim, :submitted) }
    let(:admin_user) { create(:dfe_signin_user) }
    let(:notes) { "made some changes" }

    context "when student_loan_plan is empty string" do
      subject do
        described_class.new(
          claim:,
          admin_user:,
          params: {
            notes:,
            student_loan_plan: ""
          }
        )
      end

      it "saves it as nil" do
        subject.valid?
        subject.save
        expect(claim.reload.student_loan_plan).to be_nil
      end
    end

    context "when setting the banking name" do
      context "when the banking name is set by a non service admin" do
        it "is not updated" do
          claim = create(
            :claim,
            :submitted,
            banking_name: "Old banking name"
          )

          admin_user = create(:dfe_signin_user, :service_operator)

          form = described_class.new(
            claim: claim,
            admin_user: admin_user,
            params: {
              notes: "made some changes",
              banking_name: "New banking name"
            }
          )

          expect(form).not_to be_valid

          expect(form.errors[:banking_name]).to include(
            "You do not have permission to change the banking name"
          )
        end
      end

      context "when the banking name is set by a service admin" do
        it "is updated" do
          claim = create(
            :claim,
            :submitted,
            banking_name: "Old banking name"
          )

          admin_user = create(
            :dfe_signin_user,
            :service_admin,
            granted_permissions: %w[banking_name.write]
          )

          form = described_class.new(
            claim: claim,
            admin_user: admin_user,
            params: {
              notes: "made some changes",
              banking_name: "New banking name"
            }
          )

          expect(form).to be_valid

          expect { form.save }.to(
            change { claim.reload.banking_name }
              .from("Old banking name")
              .to("New banking name")
          )
        end
      end

      context "setting the award amount" do
        context "when the award amount is amendable" do
          it "is updated" do
            claim = create(
              :claim,
              :submitted,
              eligibility_attributes: {
                award_amount: 1000
              }
            )

            form = described_class.new(
              claim: claim,
              admin_user:,
              params: {
                notes: "made some changes",
                award_amount: 2000
              }
            )

            expect(form).to be_valid

            expect { form.save }.to(
              change { claim.reload.eligibility.award_amount }.from(1000).to(2000)
              .and(change { claim.reload.read_attribute(:award_amount) }.to(2000))
            )
          end
        end

        context "when the award amount is not amendable" do
          it "is not updated" do
            claim = create(
              :claim,
              :submitted,
              policy: Policies::EarlyYearsPayments,
              eligibility_attributes: {
                award_amount: 1000
              }
            )

            form = described_class.new(
              claim: claim,
              admin_user:,
              params: {
                notes: "made some changes",
                award_amount: 2000
              }
            )

            expect(form).not_to be_valid

            expect(form.errors[:award_amount]).to include(
              "Award amount cannot be changed for this policy"
            )

            expect { form.save }.to(
              not_change { claim.reload.eligibility.award_amount }.and(
                not_change { claim.read_attribute(:award_amount) }
              )
            )
          end
        end
      end
    end

    context "when a value is missing in the params" do
      it "is unchanged from the claim's value" do
        claim = create(
          :claim,
          :submitted,
          email_address: "test@example.com",
          date_of_birth: Date.new(1970, 1, 1)
        )

        form = described_class.new(
          claim: claim,
          admin_user:,
          params: {
            notes: "made some changes",
            email_address: "test2@example.com"
          }
        )

        expect { expect(form.save).to be true }.to_not(
          change { claim.reload.date_of_birth }
        )
      end
    end
  end

  describe "bank details permissions" do
    let(:claim) do
      create(
        :claim,
        :submitted,
        banking_name: "Old banking name",
        bank_sort_code: "010203",
        bank_account_number: "12345678"
      )
    end

    # A service admin, so the old role check would allow every change.
    let(:admin_user) { create(:dfe_signin_user, :service_admin) }

    def grant(permission)
      create(:admin_permissions_grant, user: admin_user, permission: permission)
    end

    def form_with(params)
      described_class.new(
        claim: claim,
        admin_user: admin_user,
        params: params.merge(notes: "made some changes")
      )
    end

    context "when the user has no bank permissions" do
      it "does not allow changing the bank account details" do
        form = form_with(
          bank_sort_code: "111213",
          bank_account_number: "87654321"
        )

        expect(form).not_to be_valid
        expect(form.errors[:bank_sort_code]).to include(
          "You do not have permission to change the bank sort code"
        )
        expect(form.errors[:bank_account_number]).to include(
          "You do not have permission to change the bank account number"
        )
      end

      it "does not allow changing the banking name" do
        form = form_with(banking_name: "New banking name")

        expect(form).not_to be_valid
        expect(form.errors[:banking_name]).to include(
          "You do not have permission to change the banking name"
        )
      end

      it "disables the bank fields" do
        form = form_with({})

        expect(form.field_disabled?(:bank_sort_code)).to be true
        expect(form.field_disabled?(:bank_account_number)).to be true
        expect(form.field_disabled?(:banking_name)).to be true
      end
    end

    context "when the user has been granted bank_account_details.write" do
      before { grant("bank_account_details.write") }

      it "allows changing the bank account details" do
        form = form_with(
          bank_sort_code: "111213",
          bank_account_number: "87654321"
        )

        expect(form).to be_valid

        form.save

        expect(claim.reload.bank_sort_code).to eq("111213")
        expect(claim.bank_account_number).to eq("87654321")
      end

      it "does not allow changing the banking name" do
        form = form_with(banking_name: "New banking name")

        expect(form).not_to be_valid
        expect(form.errors[:banking_name]).to include(
          "You do not have permission to change the banking name"
        )
      end
    end

    context "when the user has been granted banking_name.write" do
      before { grant("banking_name.write") }

      it "allows changing the banking name" do
        form = form_with(banking_name: "New banking name")

        expect(form).to be_valid

        expect { form.save }.to(
          change { claim.reload.banking_name }
            .from("Old banking name")
            .to("New banking name")
        )
      end

      it "does not allow changing the bank account details" do
        form = form_with(bank_sort_code: "111213")

        expect(form).not_to be_valid
        expect(form.errors[:bank_sort_code]).to include(
          "You do not have permission to change the bank sort code"
        )
      end
    end
  end
end
