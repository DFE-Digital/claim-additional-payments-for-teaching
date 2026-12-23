module AutomatedChecks
  module ClaimVerifiers
    module TargetedRetentionIncentivePayments
      class CensusSubjectsTaught
        TASK_NAME = "census_subjects_taught".freeze

        def initialize(claim:)
          @claim = claim
        end

        def perform
          return if claim.tasks.census_subjects_taught.exists?

          return unless Random.rand(100) < check_threshold

          census_subjects = SchoolWorkforceCensus.where(
            teacher_reference_number: claim.eligibility.teacher_reference_number
          ).pluck(:subject_description_sfr)

          if census_subjects.none?
            create_task(
              match: nil,
              note: "[School Workforce Census] - No data"
            )
            return
          end

          note_body = census_subjects.each_with_index.map do |subject, index|
            "Subject #{index + 1}: #{subject}"
          end.join("\n")

          eligibile_subjects = SchoolWorkforceCensus::
            TARGETED_RETENTION_INCENTIVE_ELIGIBLE_SUBJECTS.values.flatten

          eligibile_census_subjects = census_subjects.select do |subject|
            eligibile_subjects.include?(subject)
          end

          if eligibile_census_subjects.any?
            create_task(
              match: :any,
              passed: true,
              note: <<~HTML
                [School Workforce Census] - Eligibile
                <pre>#{note_body}</pre>
              HTML
            )
          else
            create_task(
              match: :none,
              note: <<~HTML
                [School Workforce Census] - Ineligible
                <pre>#{note_body}</pre>
              HTML
            )
          end
        end

        private

        attr_reader :claim

        def check_threshold
          Journeys::TargetedRetentionIncentivePayments
            .configuration
            .census_subjects_taught_check_threshold
        end

        def create_task(match:, note:, passed: nil)
          manual = passed ? false : nil

          task = claim.tasks.build(
            {
              name: TASK_NAME,
              claim_verifier_match: match,
              passed: passed,
              manual: manual
            }
          )

          ApplicationRecord.transaction do
            task.save!(context: :claim_verifier)

            claim.notes.create!(
              {
                body: note,
                label: TASK_NAME,
                created_by: nil
              }
            )
          end

          task
        end
      end
    end
  end
end
