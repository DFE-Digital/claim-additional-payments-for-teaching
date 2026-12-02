# Run me with `rails runner db/data/20261202144654_backfill_admin_permissions.rb`

# Give existing admins the permissions matching their DfE Sign-in role.

admin_role = DfeSignIn::User::SERVICE_ADMIN_DFE_SIGN_IN_ROLE_CODE
operator_role = DfeSignIn::User::SERVICE_OPERATOR_DFE_SIGN_IN_ROLE_CODE
basic_permissions = %w[admin.read admin.write].freeze

granted_at = Time.current

ApplicationRecord.transaction do
  DfeSignIn::User.admin.not_deleted.find_each do |user|
    permissions =
      if user.role_codes.include?(admin_role)
        Admin::Permissions::ALL
      elsif user.role_codes.include?(operator_role)
        basic_permissions
      else
        []
      end

    existing = user.permission_grants.active.pluck(:permission)

    (permissions - existing).each do |permission|
      user.permission_grants.create!(
        permission: permission,
        granted_at: granted_at
      )
    end
  end
end
