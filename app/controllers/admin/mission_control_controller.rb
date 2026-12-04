class Admin::MissionControlController < Admin::BaseAdminController
  private

  def admin_sign_in_path
    "/admin/auth/sign-in"
  end
end
