module PendingAdminActions
  class Notifier
    attr_reader :action

    def initialize(action)
      @action = action
    end

    def call
      DfeSignIn::User.service_admins
        .where.not(id: action.requested_by_id)
        .find_each do |administrator|
          AdminMailer.pending_admin_action(
            email_address: administrator.email,
            action_title: action.title,
            requester_name: action.requested_by.full_name,
            action_url: action_url
          ).deliver_later
        end
    end

    private

    def action_url
      Rails.application.routes.url_helpers.admin_pending_admin_actions_url(
        host: ENV.fetch("CANONICAL_HOSTNAME"),
        protocol: "https"
      )
    end
  end
end
