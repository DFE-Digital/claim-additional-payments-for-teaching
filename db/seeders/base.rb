require "factory_bot"
require "tempfile"

module Seeders
  class Base
    def call
      load_factory_bot_definitions

      puts "Seeding feature flags..."
      toggle_feature_flags

      puts "Seeding admin users..."
      seed_admin_users

      puts "Seeding journey configs..."
      create_journey_configurations

      puts "Seeding payroll runs..."
      seed_payroll_runs

      puts "Seeding claims..."
      seed_claims

      puts "Seeding eligible FE providers..."
      seed_eligible_fe_providers

      puts "Importing schools from GIAS..."
      SchoolDataImporterJob.perform_now if School.count < 500

      puts "Seeding eligible STRI schools..."
      seed_eligible_stri_schools
    end

    private

    def load_factory_bot_definitions
      FactoryBot.find_definitions
    rescue FactoryBot::DuplicateDefinitionError
      nil
    end

    def create_journey_configurations
      Journeys.available.each do |journey|
        Journeys::Configuration
          .create!(
            routing_name: journey.routing_name,
            current_academic_year: AcademicYear.current,
            open_for_submissions: true,
            close_at: 100.year.from_now.in_time_zone("London")
          )
      end
    end

    def toggle_feature_flags
      FeatureFlag.enable!("fe_provider_dashboard")
      FeatureFlag.enable!("eytfi_journey")
      FeatureFlag.enable!("new_stri")
    end

    def seed_admin_users
      create_admin_user(
        dfe_sign_in_id: "seed-admin-all-permissions",
        given_name: "All",
        family_name: "Permissions",
        email: "all.permissions@example.com",
        role_codes: [
          DfeSignIn::User::SERVICE_OPERATOR_DFE_SIGN_IN_ROLE_CODE,
          DfeSignIn::User::SERVICE_ADMIN_DFE_SIGN_IN_ROLE_CODE
        ],
        permissions: Admin::Permissions::ALL
      )

      create_admin_user(
        dfe_sign_in_id: "seed-admin-basic-permissions",
        given_name: "Basic",
        family_name: "Permissions",
        email: "basic.permissions@example.com",
        role_codes: [DfeSignIn::User::SERVICE_OPERATOR_DFE_SIGN_IN_ROLE_CODE],
        permissions: %w[admin.read admin.write]
      )
    end

    def create_admin_user(permissions:, **attributes)
      user = DfeSignIn::User.create!(
        user_type: "admin",
        organisation_name: "Department for Education",
        **attributes
      )

      permissions.each do |permission|
        Admin::Permissions::Grant.create!(
          user: user,
          permission: permission,
          granted_at: Time.zone.now
        )
      end
    end

    def seed_payroll_runs
      FactoryBot.create(
        :payroll_run,
        :confirmation_report_uploaded,
        claims_counts: {
          Policies::StudentLoans => 2,
          Policies::EarlyCareerPayments => 2,
          Policies::TargetedRetentionIncentivePayments => 2,
          [Policies::StudentLoans, Policies::EarlyCareerPayments] => 2,
          [Policies::StudentLoans, Policies::TargetedRetentionIncentivePayments] => 2
        },
        created_at: 3.months.ago
      )

      FactoryBot.create(
        :payroll_run,
        :confirmation_report_uploaded,
        claims_counts: {
          Policies::StudentLoans => 2,
          Policies::EarlyCareerPayments => 2,
          Policies::TargetedRetentionIncentivePayments => 2,
          [Policies::StudentLoans, Policies::EarlyCareerPayments] => 2,
          [Policies::StudentLoans, Policies::TargetedRetentionIncentivePayments] => 2
        },
        created_at: 2.months.ago
      )

      FactoryBot.create(
        :payroll_run,
        :confirmation_report_uploaded,
        claims_counts: {
          Policies::StudentLoans => 2,
          Policies::EarlyCareerPayments => 2,
          Policies::TargetedRetentionIncentivePayments => 2,
          [Policies::StudentLoans, Policies::EarlyCareerPayments] => 2,
          [Policies::StudentLoans, Policies::TargetedRetentionIncentivePayments] => 2
        },
        created_at: 1.months.ago
      )
    end

    def seed_claims
      Policies.all.each do |policy|
        FactoryBot.create_list(:claim, rand(10..20), :approved, policy: policy)
        FactoryBot.create_list(:claim, rand(5..10), :submitted, policy: policy)
        FactoryBot.create_list(:claim, rand(5..10), :submitted, :bank_details_not_validated, policy: policy)
        FactoryBot.create_list(:claim, rand(5..10), :rejected, policy: policy)
      end
    end

    def seed_eligible_fe_providers
      file = File.new(Rails.root.join("spec/fixtures/files/eligible_fe_providers.csv"))

      file_upload = FileUpload.create(
        uploaded_by: DfeSignIn::User.first,
        body: File.read(file),
        target_data_model: Policies::FurtherEducationPayments::EligibleFeProvider.to_s,
        academic_year: AcademicYear.current.to_s
      )

      Policies::FurtherEducationPayments::EligibleFeProvidersImporter.new(file, AcademicYear.current).run(file_upload.id)
      file_upload.completed_processing!
    end

    def seed_eligible_stri_schools
      academic_year = Journeys::TargetedRetentionIncentivePayments
        .configuration.current_academic_year

      admin_user = DfeSignIn::User.first

      # 106653, Penistone Grammar School
      # 135346, Sir Tom Finney Community High School
      # 100053, Acland Burghley School
      # 100006, Heath School
      # 100049, Haverstock School
      # 100050, Parliament Hill School
      # 104018, Holly Lodge High School College of Science
      # 104019, St Michael's Church of England High School
      # 104259, St Thomas More Catholic School, Willenhall
      # 108119, John Jamieson School
      # 134865, Lansbury Bridge School
      # 138697, New Bridge School

      csv_data = <<~CSV
        school_urn,award_amount
        106653,3000
        135346,3000
        100053,3000
        100006,4000
        100049,4000
        100050,4000
        104018,5000
        104019,5000
        104259,5000
        108119,6000
        134865,6000
        138697,6000
      CSV

      file = Tempfile.new
      file.write(csv_data)
      file.rewind

      importer = Policies::TargetedRetentionIncentivePayments::AwardCsvImporter.new(
        academic_year:,
        csv_data: file,
        admin_user:
      )

      importer.process

      file.close
      file.unlink
    end
  end
end
