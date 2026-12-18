module Journeys
  module SchoolTargetedRetentionIncentivePayments
    class ConfirmEligibilityForm < Form
      attribute :meets_eligibility_criteria, :boolean

      validates :meets_eligibility_criteria,
        inclusion: {
          in: [true, false],
          message: "Select yes if you meet the eligibility criteria"
        }

      def save
        return false if invalid?

        journey_session
          .answers
          .update!(meets_eligibility_criteria:)
      end

      def radio_options
        [
          Form::Option.new(
            id: true,
            name: "Yes"
          ),
          Form::Option.new(
            id: false,
            name: "No"
          )
        ]
      end
    end
  end
end
