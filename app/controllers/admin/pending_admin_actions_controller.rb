module Admin
  class PendingAdminActionsController < BaseAdminController
    before_action :ensure_service_admin

    def index
      @pending_actions = PendingAdminAction.pending.order(created_at: :desc)
      @approved_actions = PendingAdminAction.approved
        .where(requested_by: admin_user)
        .order(approved_at: :desc)
    end

    def update
      action = PendingAdminAction.find(params[:id])
      decision = update_params[:decision]

      return redirect_to(admin_pending_admin_actions_path, alert: "Invalid action decision") unless PendingAdminAction::DECISIONS.include?(decision)

      success = action.update_status_for(decision, admin_user)
      if success
        send_decision_notification(action, decision)
        redirect_to admin_pending_admin_actions_path, notice: "Action #{decision}"
      else
        redirect_to admin_pending_admin_actions_path, alert: action.errors.full_messages.to_sentence
      end
    end

    private

    def update_params
      params.permit(:decision)
    end

    def send_decision_notification(action, decision)
      case decision
      when "approved"
        send_approved_notification(action)
      when "rejected"
        send_rejected_notification(action)
      end
    end

    def send_approved_notification(action)
      AdminMailer.pending_admin_action_approved(
        email_address: action.requested_by.email,
        action_title: action.title,
        approver_name: admin_user.full_name,
        action_url: admin_pending_admin_actions_url(host: ENV.fetch("CANONICAL_HOSTNAME"), protocol: "https")
      ).deliver_later
    end

    def send_rejected_notification(action)
      AdminMailer.pending_admin_action_rejected(
        email_address: action.requested_by.email,
        action_title: action.title,
        rejecting_admin_name: admin_user.full_name,
        action_url: admin_pending_admin_actions_url(host: ENV.fetch("CANONICAL_HOSTNAME"), protocol: "https")
      ).deliver_later
    end
  end
end
