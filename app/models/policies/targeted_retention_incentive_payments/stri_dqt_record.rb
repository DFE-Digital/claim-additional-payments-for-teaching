module Policies
  module TargetedRetentionIncentivePayments
    class StriDqtRecord
      attr_reader :record

      def initialize(record)
        @record = record
      end

      # QTS award date must be before the AY window opens
      # AND be within 5 years
      def qts_years_exceeded?
        return true if academic_year_awarded_qts.blank?

        current_academic_year = Journeys::SchoolTargetedRetentionIncentivePayments.configuration.current_academic_year

        academic_year_awarded_qts.start_year < (current_academic_year - 5).start_year
      end

      def qts_years_too_early?
        return true if academic_year_awarded_qts.blank?

        current_academic_year = Journeys::SchoolTargetedRetentionIncentivePayments.configuration.current_academic_year

        academic_year_awarded_qts.start_year >= current_academic_year.start_year
      end

      def qts_eligible?
        !qts_years_exceeded? && !qts_years_too_early?
      end

      def eligible_subjects
        record.held_routes_to_professional_statuses.flat_map(&:subjects).select do |subject|
          subject.eligible_stri_subject_by_code? || subject.eligible_stri_subject_by_name?
        end
      end

      def subject_eligible?
        eligible_subjects.any?
      end

      def eligible_degrees
        degrees = DqtHigherEducationQualification.where(
          teacher_reference_number: record.teacher_reference_number
        )

        degrees.select do |degree|
          DqtRecord::ELIGIBLE_CODES.include?(degree.subject_code)
        end
      end

      def degree_eligible?
        eligible_degrees.any?
      end

      private

      def qts_award_date
        record.qts_award_date
      end

      def academic_year_awarded_qts
        AcademicYear.for(qts_award_date)
      end
    end
  end
end
