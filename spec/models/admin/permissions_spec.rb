require "rails_helper"

RSpec.describe Admin::Permissions do
  describe ".permitted?" do
    context "when the admin_permissions feature flag is disabled" do
      it "is true for a service admin without a grant" do
        user = create(:dfe_signin_user, :service_admin)

        expect(described_class.permitted?(user, "journeys.write")).to be true
      end

      it "is false for a service operator with a grant" do
        user = create(:dfe_signin_user, :service_operator)
        create(
          :admin_permissions_grant,
          user: user,
          permission: "journeys.write"
        )

        expect(described_class.permitted?(user, "journeys.write")).to be false
      end
    end

    context "when the admin_permissions feature flag is enabled" do
      before { FeatureFlag.enable!(:admin_permissions) }

      it "is false for a service admin without a grant" do
        user = create(:dfe_signin_user, :service_admin)

        expect(described_class.permitted?(user, "journeys.write")).to be false
      end

      it "is true for a service operator with a grant" do
        user = create(:dfe_signin_user, :service_operator)
        create(
          :admin_permissions_grant,
          user: user,
          permission: "journeys.write"
        )

        expect(described_class.permitted?(user, "journeys.write")).to be true
      end
    end
  end
end
