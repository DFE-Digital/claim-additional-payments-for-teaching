module PendingAdminActions
  class Handler
    HANDLER_TYPES = %w[
      run_payroll
      upload_payment_confirmation
      amend_claim_bank_details
    ].freeze

    def self.for(action_type, **options)
      raise KeyError, action_type unless HANDLER_TYPES.include?(action_type)

      "PendingAdminActions::#{action_type.camelize}".constantize.new(**options)
    end
  end
end
