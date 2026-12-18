require "csv"

module Reports
  class EytrpBusinessAnalysis
    NAME = "EYTRP business analysis"
    HEADERS = [
      "Link",
      "Reference",
      "Submitted at",
      "provider_claim_count",
      "identity confirmation",
      "qualifications",
      "employment",
      "HMRC response",
      "HMRC number of employments found",
      "HMRC check",
      "HMRC check status",
      "HMRC check failure reason",
      "HMRC employer names",
      "HMRC employer payee references",
      "Nursery name",
      "Nursery employer payee references",
      "Nursery registered person",
      "Nursery registered person has ineligible nurseries",
      "Student loan plan",
      "Decisions"
    ].freeze

    def self.ineligible_registered_people_for(nurseries)
      Policies::EarlyYearsTeachersFinancialIncentivePayments::EligibleEytfiProvider
        .where(
          eligible: false,
          file_upload_id: nurseries.map(&:file_upload_id).uniq
        )
        .distinct
        .pluck(:file_upload_id, :registered_person_name)
        .to_set
    end

    def to_csv
      claims = Claim
        .includes(:tasks, :eligibility, :decisions, :events)
        .by_policy(Policies::EarlyYearsTeachersFinancialIncentivePayments)
        .by_academic_year(AcademicYear.new(2026))
        .where.not(submitted_at: nil)
        .order(created_at: :asc)

      # Eager load the look up for ineligible registered person to avoid an
      # N + 1
      nurseries = claims.map { it.eligibility.nursery }
      ineligible_registered_people =
        self.class.ineligible_registered_people_for(nurseries)

      rows = claims.zip(nurseries).map do |claim, nursery|
        Row.new(
          claim: claim,
          nursery: nursery,
          ineligible_registered_people: ineligible_registered_people
        ).to_s
      end

      CSV.generate_line(HEADERS) + rows.join
    end

    class Row
      def initialize(claim:, nursery:, ineligible_registered_people:)
        @claim = claim
        @nursery = nursery
        @ineligible_registered_people = ineligible_registered_people
      end

      def to_s
        CSV.generate_line(to_a)
      end

      def to_a
        [
          admin_site_link,
          claim.reference,
          claim.submitted_at.iso8601,
          provider_claim_count_status,
          "PASS", # Identity confirm is always a pass
          eligibility.ey_qualification,
          employment_status,
          hmrc_response_status,
          hmrc_employments.count,
          employment_data["check"],
          employment_data["passed"],
          employment_data["failure_reason"].presence || "N/A",
          hmrc_employer_names.join(";"),
          hmrc_paye_references.join(";"),
          strip_commas(nursery.name),
          nursery.paye_references.join(";"),
          strip_commas(nursery.registered_person_name),
          ineligible_registered_person? ? "TRUE" : "FALSE",
          student_loan_plan_status,
          decision_summary
        ]
      end

      private

      attr_reader :claim, :nursery, :ineligible_registered_people

      def strip_commas(value)
        value.to_s.tr(",", " ")
      end

      def eligibility
        claim.eligibility
      end

      def task(name)
        claim.tasks.detect { it.name == name }
      end

      def employment_task
        task("employment")
      end

      def employment_data
        employment_task&.data || {}
      end

      def hmrc_employments
        @hmrc_employments ||= employment_checker.send(:employments)
      end

      def hmrc_employer_names
        hmrc_employments.map { strip_commas(it.dig("employer", "name")) }
      end

      def hmrc_paye_references
        hmrc_employments.map { it.dig("employer", "payeReference") }
      end

      def employment_checker
        Journeys::EarlyYearsTeachersFinancialIncentivePayments::EmploymentCheck
          .new(
            setting: nursery,
            hmrc_response_status: eligibility.hmrc_response_status,
            hmrc_response_body: eligibility.hmrc_response_body
          )
      end

      def admin_site_link
        Rails.application.routes.url_helpers.admin_claim_tasks_url(
          claim,
          host: "claim-additional-teaching-payment.service.gov.uk",
          protocol: "https"
        )
      end

      def ineligible_registered_person?
        ineligible_registered_people.include?(
          [
            nursery.file_upload_id,
            nursery.registered_person_name
          ]
        )
      end

      def provider_claim_count_status
        task_names = claim.claim_checking_tasks.applicable_task_names

        return "N/A" if task_names.exclude?("provider_claim_count")

        case task("provider_claim_count")&.passed
        when true then "PASS"
        when false then "FAIL"
        else "INCOMPLETE"
        end
      end

      def employment_status
        case employment_task&.passed
        when true
          (employment_task.manual == false) ? "AUTO PASS" : "MANUAL PASS"
        when false then "MANUAL FAIL"
        else "INCOMPLETE"
        end
      end

      def hmrc_response_status
        case eligibility.hmrc_response_status
        when 200 then "FOUND"
        when 404 then "NOT FOUND"
        else "ERROR"
        end
      end

      def student_loan_plan_status
        student_loan_plan_task = task("student_loan_plan")

        return "N/A" unless student_loan_plan_task

        case student_loan_plan_task.passed
        when true then "PASSED"
        when false then "FAILED"
        else "INCOMPLETE"
        end
      end

      def decision_summary
        decisions.map(&:summary).join(";")
      end

      def decisions
        @decisions ||= claim.decisions.sort_by(&:created_at).map do |decision|
          qa_at = qa_events.detect { |e| e.entity == decision }&.created_at

          DecisionPresenter.new(decision, qa_at)
        end
      end

      def qa_events
        @qa_events ||= claim.events.select { it.name == "task_qa_completed" }
      end

      class DecisionPresenter < Struct.new(:decision, :qa_at)
        def summary
          line = []

          line << (decision.approved ? "APPROVED" : "REJECTED")

          if rejection_reasons.any?
            line << %("#{rejection_reasons.join(",")}")
          end

          if qa_at
            line << "(QA)"
          end

          if decision.undone
            line << "UNDONE"
          end

          line << decision.created_at.to_date.iso8601

          line.join(" ")
        end

        private

        def rejection_reasons
          decision
            .rejected_reasons
            .select { |_, result| result.to_i == 1 }
            .keys
        end
      end
    end
  end
end
