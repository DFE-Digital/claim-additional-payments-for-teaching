module Journeys
  module EarlyYearsTeachersFinancialIncentivePayments
    class CheckYourAnswersForm < Form
      attr_reader :claim

      attribute :claimant_declaration, :boolean

      validates :claimant_declaration,
        presence: {
          message: "Tick the box to confirm that the information " \
          "provided in this form is correct to the best of " \
          "your knowledge"
        }

      validate :validate_claimant_is_eligible

      def save
        return false if invalid?

        journey_session.answers.update!(claimant_declaration:)

        journey::AnswersStudentLoansDetailsUpdater.call(journey_session)

        @claim = build_claim

        ApplicationRecord.transaction do
          set_attributes_for_claim_submission
          claim.save!
          mark_service_access_code_as_used!
          Event.create(claim:, name: "claim_submitted")
        end

        trigger_malware_scan_jobs

        claim.policy.mailer.submitted(claim).deliver_later
        ClaimVerifierJob.perform_later(claim)

        journey_session.answers.update!(submitted_claim_id: claim.id)

        session[:submitted_claim_id] = claim.id
        clear_claim_session

        true
      end

      private

      def eligibility_checker
        @eligibility_checker ||= journey::EligibilityChecker.new(journey_session:)
      end

      def validate_claimant_is_eligible
        if eligibility_checker.ineligible?
          errors.add(:base, "You are not eligible")
        end
      end

      def build_claim
        Claim.new.tap do |claim|
          claim.eligibility ||= main_eligibility
          claim.policy ||= main_eligibility.policy
          claim.started_at = journey_session.created_at

          answers.attributes.each do |name, value|
            if claim.respond_to?(:"#{name}=")
              claim.public_send(:"#{name}=", value)
            end
          end

          claim.award_amount = Policies::EarlyYearsTeachersFinancialIncentivePayments.award_amount

          claim.onelogin_uid = answers.teacher_auth_one_login_uid

          claim.email_address = answers.teacher_auth_email
          claim.first_name = first_name
          claim.surname = last_name
          claim.date_of_birth = answers.teacher_auth_verified_date_of_birth
        end
      end

      def first_name
        answers.teacher_auth_verified_name.split(" ").first
      end

      def last_name
        answers.teacher_auth_verified_name.split(" ").last
      end

      def main_eligibility
        @main_eligibility ||= Policies::
          EarlyYearsTeachersFinancialIncentivePayments::
          Eligibility.new.tap do |eligibility|
          set_eligibility_attributes(eligibility)
        end
      end

      def set_eligibility_attributes(eligibility)
        answers.attributes.each do |name, value|
          if eligibility.respond_to?(:"#{name}=")
            eligibility.public_send(:"#{name}=", value)
          end
        end

        eligibility.award_amount = Policies::EarlyYearsTeachersFinancialIncentivePayments.award_amount
        eligibility.eligible_eytfi_provider_urn = answers.nursery.urn
        eligibility.teacher_reference_number = answers.teacher_auth_teacher_reference_number
        eligibility.hmrc_employment_check_passed = answers.hmrc_employment_check_passed?

        if answers.hmrc_response_received?
          eligibility.hmrc_response_status = answers.hmrc_response_status
          eligibility.hmrc_response_body = answers.hmrc_response_body
          eligibility.employment_check_date_range_start = Journeys::EarlyYearsTeachersFinancialIncentivePayments::EmploymentCheck.earliest_date_to_check
          eligibility.employment_check_date_range_end = Date.current
        end

        confirmed_blobs = ActiveStorage::Blob.where(id: answers.confirmed_employment_proof_blob_ids)
        confirmed_blobs.each { |blob| eligibility.employment_proofs.attach(blob) }
      end

      def set_attributes_for_claim_submission
        claim.journey_session = journey_session
        claim.reference ||= generate_reference
        claim.submitted_at = Time.zone.now
        claim.decision_deadline = claim.decision_deadline_date
      end

      def generate_reference
        loop {
          ref = Reference.new.to_s
          break ref unless Claim.exists?(reference: ref)
        }
      end

      def trigger_malware_scan_jobs
        answers.confirmed_employment_proof_blob_ids.each do |blob_id|
          BlobMalwareScanResultJob.perform_later(blob_id)
        end
      end

      def mark_service_access_code_as_used!
        access_code = Journeys::ServiceAccessCode.find_by(
          code: answers.service_access_code,
          journey: journey_session.journey_class
        )
        access_code&.mark_as_used!
      end

      def clear_claim_session
        key = "#{Journeys::EarlyYearsTeachersFinancialIncentivePayments.routing_name}_journeys_session_id"
        session.delete(key)
      end
    end
  end
end
