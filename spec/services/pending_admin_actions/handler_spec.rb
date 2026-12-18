require "rails_helper"

RSpec.describe PendingAdminActions::Handler do
  it "raises for an unknown action type" do
    expect {
      described_class.for("unknown", admin_user: build(:dfe_signin_user))
    }.to raise_error(KeyError)
  end
end
