module Journeys
  module SchoolTargetedRetentionIncentivePayments
    class EligibilityChecker
      attr_reader :journey_session

      delegate_missing_to :answers

      def initialize(journey_session:)
        @journey_session = journey_session
      end

      def ineligible?
        ineligibility_reason.present?
      end

      def ineligibility_reason
        return :school_ineligible if indicated_ineligible_school?
        return :at_least_half_contracted_hours if not_at_least_half_contracted_hours?
        return :eligibility_criteria_not_met if eligibility_criteria_not_met?

        return :incorrect_details if answers.correct_details == false

        ineligible_course = dqt_record.record.found? && !dqt_record.subject_eligible?
        ineligible_degree = dqt_record.record.found? && !dqt_record.degree_code_eligible?

        if ineligible_course && ineligible_degree
          return :ineligible_qualification
        end

        return :teaching_years_exceeded if dqt_record.record.found? && dqt_record.qts_years_exceeded?
        return :teaching_years_too_early if dqt_record.record.found? && dqt_record.qts_years_too_early?

        :claim_cancelled if claim_cancelled?
      end

      private

      def claim_cancelled?
        answers.continue_claim == false
      end

      def answers
        journey_session.answers
      end

      def indicated_ineligible_school?
        current_school.present? && !school_eligibility_class.new(current_school).eligible?
      end

      def school_eligibility_class
        Policies::TargetedRetentionIncentivePayments::SchoolEligibility
      end

      def not_at_least_half_contracted_hours?
        !answers.half_contracted_hours.nil? && answers.half_contracted_hours == false
      end

      def eligibility_criteria_not_met?
        answers.meets_eligibility_criteria == false
      end
    end
  end
end
