module AutomatedChecks
  module ClaimVerifiers
    module TargetedRetentionIncentivePayments
      class TeacherAuthIdentityConfirmation
        TASK_NAME = "teacher_auth_identity_confirmation".freeze

        def initialize(claim:)
          @claim = claim
        end

        def perform
          return if claim.tasks.teacher_auth_identity_confirmation.exists?

          notes = []

          unless national_insurance_number_matched?
            notes << create_field_note(
              field: "National insurance number",
              claimant: claim.national_insurance_number,
              teacher_auth: trs_national_insurance_number
            )
          end

          if dqt_teacher.active_alert?
            notes << claim.notes.create!(
              label: TASK_NAME,
              body: "IMPORTANT: Teacher’s identity has an active alert. " \
                "Speak to manager before checking this claim.",
              important: true
            )
          end

          task = if notes.any?
            claim.tasks.build(
              name: TASK_NAME,
              claim_verifier_match: :any,
              passed: nil,
              manual: false
            )
          else
            claim.tasks.build(
              name: TASK_NAME,
              claim_verifier_match: :all,
              passed: true,
              manual: false
            )
          end

          task.save!(context: :claim_verifier)

          task
        end

        private

        attr_reader :claim

        def dqt_teacher
          @dqt_teacher ||= Dqt::Teacher.new(claim.dqt_teacher_status)
        end

        def trs_national_insurance_number
          dqt_teacher.national_insurance_number
        end

        def national_insurance_number_matched?
          return false if trs_national_insurance_number.blank?

          normalise(claim.national_insurance_number) ==
            normalise(trs_national_insurance_number)
        end

        def normalise(national_insurance_number)
          national_insurance_number.to_s.gsub(/\s/, "").upcase
        end

        def create_field_note(field:, claimant:, teacher_auth:)
          body = <<~HTML
            [Teacher Auth Identity] - #{field} not matched:
            <pre>
              Claimant:     <span class="dark-grey">"</span><span class="red">#{claimant}</span><span class="dark-grey">"</span>
              Teacher Auth: <span class="dark-grey">"</span><span class="green">#{teacher_auth}</span><span class="dark-grey">"</span>
            </pre>
          HTML

          claim.notes.create!(label: TASK_NAME, body: body)
        end
      end
    end
  end
end
