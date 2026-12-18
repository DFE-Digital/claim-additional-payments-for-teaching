FactoryBot.define do
  factory :pending_admin_action do
    action_type { "run_payroll" }
    title { "Run payroll" }
    status { "pending" }
    payload { {} }
    proposed_changes { [] }
    association :requested_by, factory: :dfe_signin_user
  end
end
