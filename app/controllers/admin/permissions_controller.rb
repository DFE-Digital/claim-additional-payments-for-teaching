module Admin
  class PermissionsController < BaseAdminController
    permissions \
      edit: "permissions.write",
      update: "permissions.write"

    before_action :ensure_service_admin, unless: :admin_permissions_enabled?

    def edit
      @form = Admin::Permissions::GrantsForm.new(editor: current_admin)
    end

    def update
      @form = Admin::Permissions::GrantsForm.new(
        editor: current_admin,
        grants: params.fetch(:grants, {})
      )

      @form.save

      redirect_to edit_admin_permissions_path, notice: "Permissions updated"
    end
  end
end
