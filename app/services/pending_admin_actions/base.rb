module PendingAdminActions
  class Base
    attr_reader :admin_user

    def initialize(admin_user:)
      @admin_user = admin_user
    end

    def action_type
      raise NotImplementedError
    end

    def title
      PendingAdminAction::TITLES.fetch(action_type)
    end

    private

    def approved_action(resource_id: nil)
      scope = PendingAdminAction.approved
        .where(action_type:, requested_by: admin_user)

      scope = resource_id ? scope.where(resource_id:) : scope
      scope.first
    end

    def pending_action(resource_id: nil)
      scope = PendingAdminAction.pending
        .where(action_type:, requested_by: admin_user)

      scope = resource_id ? scope.where(resource_id:) : scope
      scope.first
    end

    def submit(payload:, proposed_changes:, resource_id: nil, file: nil)
      action = PendingAdminAction.create!(
        action_type:,
        title:,
        requested_by: admin_user,
        resource_id:,
        proposed_changes:,
        payload:
      )
      action.file.attach(file) if file
      PendingAdminActions::Notifier.new(action).call
      action
    end

    def cancel_and_resubmit(action, payload:, proposed_changes:, resource_id: nil, file: nil)
      action.cancel!(admin_user)
      submit(
        payload:,
        proposed_changes:,
        resource_id:,
        file:
      )
    end

    def complete(action)
      action.complete!
    end
  end
end
