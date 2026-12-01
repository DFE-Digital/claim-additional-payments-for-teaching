module Admin
  module Permissions
    ALL = %w[
      admin.read
      admin.write
      bank_account_details.write
      banking_name.write
      journeys.write
      payroll.write
      payroll_confirmation.write
      permissions.write
      service_access_links.write
      service_csv_uploads.read
      service_csv_uploads.write
    ].freeze

    def self.permitted?(user, permission)
      if FeatureFlag.enabled?(:admin_permissions)
        user.permitted?(permission)
      else
        user.is_service_admin?
      end
    end

    def self.table_name_prefix
      "admin_permissions_"
    end
  end
end
