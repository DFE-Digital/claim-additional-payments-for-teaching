module Admin
  module Permissions
    module Enforcement
      extend ActiveSupport::Concern

      included do
        class_attribute :action_permissions,
          instance_writer: false,
          default: {}.freeze

        before_action :ensure_permitted
      end

      class_methods do
        def permissions(action_permission_map)
          self.action_permissions = action_permissions
            .merge(action_permission_map.transform_keys(&:to_s))
            .freeze
        end
      end

      private

      def ensure_permitted
        return if current_admin.permitted?(required_permission)

        render "admin/auth/failure", status: :forbidden
      end

      # Admin actions default to requiring "admin.read" or "admin.write"
      # permission.
      def required_permission
        action_permissions.fetch(action_name) do
          (request.get? || request.head?) ? "admin.read" : "admin.write"
        end
      end
    end
  end
end
