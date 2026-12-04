module Admin
  module Permissions
    class GrantsForm
      attr_reader :editor

      def initialize(editor:, grants: {})
        @editor = editor
        @grants = grants
      end

      def users
        @users ||= DfeSignIn::User
          .admin
          .not_deleted
          .where.not(id: editor.id)
          .order(:given_name, :family_name, :email)
      end

      def permissions
        ALL
      end

      def granted?(user, permission)
        active_grants.include?([user.id, permission])
      end

      def save
        now = Time.zone.now

        ActiveRecord::Base.transaction do
          users.each do |user|
            user.lock!

            current = Grant.active.where(user: user).pluck(:permission)
            requested = requested_permissions_for(user)

            (requested - current).each do |permission|
              Grant.create!(
                user: user,
                permission: permission,
                granted_by: editor,
                granted_at: now
              )
            end

            Grant
              .active
              .where(user: user, permission: current - requested)
              .update_all(revoked_at: now, revoked_by_id: editor.id)
          end
        end

        true
      end

      private

      def requested_permissions_for(user)
        Array(@grants[user.id]) & permissions
      end

      def active_grants
        @active_grants ||= Grant
          .active
          .where(user: users)
          .pluck(:user_id, :permission)
          .to_set
      end
    end
  end
end
