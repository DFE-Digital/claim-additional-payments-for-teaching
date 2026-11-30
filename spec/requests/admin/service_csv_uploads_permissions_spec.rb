require "rails_helper"

RSpec.describe "Admin service CSV upload permissions" do
  def sign_in_as_operator_with_grants(*permissions)
    operator = sign_in_as_service_operator

    permissions.each do |permission|
      create(:admin_permissions_grant, user: operator, permission: permission)
    end
  end

  def sign_in_with_permissions(*permissions)
    FeatureFlag.enable!(:admin_permissions)

    admin = create(:dfe_signin_user, :service_admin)

    permissions.each do |permission|
      create(:admin_permissions_grant, user: admin, permission: permission)
    end

    sign_in_with_admin(admin)
  end

  def csv_upload(csv, filename = "upload.csv")
    Rack::Test::UploadedFile.new(
      StringIO.new(csv),
      "text/csv",
      original_filename: filename
    )
  end

  def fixture_csv(name)
    fixture_file_upload(name, "text/csv")
  end

  describe "TPS data uploads" do
    describe "#new" do
      def perform_request = get new_admin_tps_data_upload_path

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        csv = <<~CSV
          Teacher reference number,NINO,Start Date,End Date,LA URN,School URN,Employer ID
          1000107,ZX043155C,01/07/2022,30/09/2022,111,2222,1122
        CSV

        post admin_tps_data_uploads_path,
          params: {tps_data_upload: {file: csv_upload(csv)}}
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(admin_claims_path)
      end
    end
  end

  describe "student loans data uploads" do
    describe "#new" do
      def perform_request = get new_admin_student_loans_data_upload_path

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        csv = <<~CSV
          Claim reference,NINO,Full name,Date of birth,Policy name,No of Plans Currently Repaying,Plan Type of Deduction,Amount
          TESTREF1,QQ123456A,Jo Bloggs,01/01/1990,StudentLoans,1,1,100
        CSV

        post admin_student_loans_data_uploads_path,
          params: {student_loans_data_upload: {file: csv_upload(csv)}}
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(admin_claims_path)
      end
    end
  end

  describe "school workforce census data uploads" do
    describe "#new" do
      def perform_request
        get new_admin_school_workforce_census_data_upload_path
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        csv = <<~CSV
          TRN,'GeneralSubjectDescription,1st occurance',2nd,3rd,4th,5th
          1234567,English,Physical Education,,,,
        CSV

        post admin_school_workforce_census_data_uploads_path,
          params: {
            school_workforce_census_upload: {file: csv_upload(csv)}
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(admin_claims_path)
      end
    end
  end

  describe "qualification report uploads" do
    describe "#new" do
      def perform_request = get new_admin_qualification_report_upload_path

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        post admin_qualification_report_uploads_path,
          params: {
            qualification_report_upload: {
              file: fixture_csv("example_dqt_report.csv")
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(admin_claims_path)
      end
    end
  end

  describe "DQT higher education qualification uploads" do
    describe "#new" do
      def perform_request
        get new_admin_dqt_higher_education_qualification_upload_path
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        post admin_dqt_higher_education_qualification_uploads_path,
          params: {
            dqt_higher_education_qualification_upload: {
              file: fixture_csv(
                "dqt_higher_education_qualifications_data.csv"
              )
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(admin_claims_path)
      end
    end
  end

  describe "fraud risk CSV uploads" do
    describe "#new" do
      def perform_request = get new_admin_fraud_risk_csv_upload_path

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        post admin_fraud_risk_csv_uploads_path,
          params: {
            admin_fraud_risk_csv_upload_form: {
              file: fixture_csv("fraud_risk.csv")
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(new_admin_fraud_risk_csv_upload_path)
      end
    end
  end

  describe "fraud risk CSV download" do
    describe "#show" do
      def perform_request = get admin_fraud_risk_csv_download_path(:csv)

      it "is allowed for operators without grants when the flag is off" do
        sign_in_as_service_operator

        perform_request

        expect(response).to have_http_status(:ok)
      end

      it "is forbidden without service_csv_uploads.read" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.read" do
        sign_in_with_permissions("service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "eligible EY providers" do
    let!(:journey_configuration) do
      create(
        :journey_configuration,
        :early_years_payment_provider_authenticated
      )
    end

    describe "#show" do
      def perform_request = get admin_eligible_ey_providers_path

      it "is allowed for operators without grants when the flag is off" do
        sign_in_as_service_operator

        perform_request

        expect(response).to have_http_status(:ok)
      end

      it "is forbidden without service_csv_uploads.read" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.read" do
        sign_in_with_permissions("service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      before { create(:local_authority, code: "101") }

      def perform_request
        csv = <<~CSV
          Nursery Name,EYURN / Ofsted URN,LA Code,Nursery Address,Primary Key Contact Email Address,Secondary Contact Email Address (Optional),Maximum Number Of Claims
          First Nursery,1000001,101,"1 Test Street, Test Town, TE1 1ST",primary@example.com,secondary@example.com,1
        CSV

        post admin_eligible_ey_providers_path,
          params: {eligible_ey_providers_upload: {file: csv_upload(csv)}}
      end

      it "is allowed for operators without grants when the flag is off" do
        sign_in_as_service_operator

        perform_request

        expect(response).to redirect_to(
          edit_admin_journey_configuration_path(journey_configuration)
        )
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(
          edit_admin_journey_configuration_path(journey_configuration)
        )
      end
    end
  end

  describe "eligible EYTFI providers" do
    before do
      create(
        :journey_configuration,
        :early_years_teachers_financial_incentive_payments
      )
    end

    describe "#show" do
      before do
        create(
          :file_upload,
          :with_current_academic_year,
          target_data_model:
            "Policies::EarlyYearsTeachersFinancialIncentivePayments::" \
            "EligibleEytfiProvider"
        )
      end

      def perform_request = get admin_eligible_eytfi_providers_path

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.read" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.read" do
        sign_in_with_permissions("service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        post admin_eligible_eytfi_providers_path,
          params: {
            eligible_eytfi_providers_upload: {
              academic_year: AcademicYear.current.to_s,
              file: fixture_csv("eligible_eytfi_providers.csv")
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(
          admin_file_upload_path(FileUpload.last)
        )
      end
    end
  end

  describe "eligible FE providers" do
    let!(:journey_configuration) do
      create(:journey_configuration, :further_education_payments)
    end

    describe "#show" do
      def perform_request
        get admin_eligible_fe_providers_path,
          params: {
            eligible_fe_providers_download: {
              academic_year: AcademicYear.current.to_s
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.read" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.read" do
        sign_in_with_permissions("service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        post admin_eligible_fe_providers_path,
          params: {
            eligible_fe_providers_upload: {
              academic_year: AcademicYear.current.to_s,
              file: fixture_csv("eligible_fe_providers.csv")
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(
          edit_admin_journey_configuration_path(
            journey_configuration,
            eligible_fe_providers_upload: {
              academic_year: AcademicYear.current.to_s
            }
          )
        )
      end
    end
  end

  describe "targeted retention incentive payments awards" do
    let!(:journey_configuration) do
      create(:journey_configuration, :targeted_retention_incentive_payments)
    end

    let(:academic_year) { journey_configuration.current_academic_year.to_s }

    describe "#index" do
      def perform_request
        get admin_targeted_retention_incentive_payments_awards_path,
          params: {
            policies_targeted_retention_incentive_payments_award: {
              academic_year: academic_year
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.read" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.read" do
        sign_in_with_permissions("service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end

    describe "#create" do
      def perform_request
        post admin_targeted_retention_incentive_payments_awards_path,
          params: {
            targeted_retention_incentive_payments_awards_upload: {
              academic_year: academic_year,
              csv_data: fixture_csv(
                "targeted_retention_incentive_school_awards_good.csv"
              )
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(
          edit_admin_journey_configuration_path(journey_configuration)
        )
      end
    end
  end

  describe "claimant flags CSV uploads" do
    describe "#new" do
      def perform_request = get new_admin_claimant_flags_csv_upload_path

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:ok)
      end

      it "hides the download link without service_csv_uploads.read" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response.body).not_to include("Download claimant flags CSV")
      end

      it "shows the download link with service_csv_uploads.read" do
        sign_in_with_permissions(
          "service_csv_uploads.write",
          "service_csv_uploads.read"
        )

        perform_request

        expect(response.body).to include("Download claimant flags CSV")
      end
    end

    describe "#create" do
      def perform_request
        post admin_claimant_flags_csv_uploads_path,
          params: {
            admin_claimant_flags_csv_upload_form: {
              file: fixture_csv("claimant_flagging.csv")
            }
          }
      end

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.write" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.write" do
        sign_in_with_permissions("service_csv_uploads.write")

        perform_request

        expect(response).to redirect_to(admin_claims_path)
      end
    end
  end

  describe "claimant flags CSV download" do
    describe "#show" do
      def perform_request = get admin_claimant_flags_csv_download_path(:csv)

      it "is denied to operators when the flag is off, even with grants" do
        sign_in_as_operator_with_grants(
          "service_csv_uploads.read",
          "service_csv_uploads.write"
        )

        perform_request

        expect(response).to have_http_status(:unauthorized)
      end

      it "is forbidden without service_csv_uploads.read" do
        sign_in_with_permissions("admin.read", "service_csv_uploads.write")

        perform_request

        expect(response).to have_http_status(:forbidden)
      end

      it "is allowed with service_csv_uploads.read" do
        sign_in_with_permissions("service_csv_uploads.read")

        perform_request

        expect(response).to have_http_status(:ok)
      end
    end
  end
end
