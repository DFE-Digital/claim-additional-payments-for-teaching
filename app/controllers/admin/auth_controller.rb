module Admin
  class AuthController < BaseAdminController
    skip_before_action :ensure_authenticated_user

    protect_from_forgery except: :bypass_callback

    def sign_in
    end

    def sign_out
      session.destroy
      redirect_to admin_sign_in_path, notice: "You've been signed out"
    end

    def callback
      dfe_sign_in_user = DfeSignIn::User.admin.from_session(session: admin_session, user_type: "admin")

      if dfe_sign_in_user&.has_admin_access?
        dfe_sign_in_user.regenerate_session_token
        dfe_sign_in_user.save

        session[:user_id] = dfe_sign_in_user.id
        session[:token] = dfe_sign_in_user.session_token

        redirect_to session.delete(:requested_admin_path) || admin_root_path
      else
        render "failure", status: :unauthorized
      end
    end

    def failure
    end

    alias_method :bypass_callback, :callback

    private

    def admin_session
      if DfeSignIn::Config.instance.bypass?
        dfe_sign_in_user = DfeSignIn::User.admin.find_or_initialize_by(dfe_sign_in_id: params[:dfe_sign_in_id])
        set_development_admin_identity(dfe_sign_in_user)
        dfe_sign_in_user.save!

        return developer_session
      end

      DfeSignIn::AuthenticatedSession.from_auth_hash(request.env.fetch("omniauth.auth"), user_type: "admin")
    end

    def developer_session
      DfeSignIn::AuthenticatedSession.new(
        user_id: params[:dfe_sign_in_id],
        organisation_id: nil,
        organisation_ukprn: nil,
        role_codes: params[:roles]
      )
    end

    def set_development_admin_identity(dfe_sign_in_user)
      identities = {
        "development-service-admin-1" => {
          given_name: "Service",
          family_name: "Admin 1",
          email: "service.admin.1@example.gov.uk"
        },
        "development-service-admin-2" => {
          given_name: "Service",
          family_name: "Admin 2",
          email: "service.admin.2@example.gov.uk"
        }
      }

      identity = identities[dfe_sign_in_user.dfe_sign_in_id]
      dfe_sign_in_user.assign_attributes(identity) if identity
    end
  end
end
