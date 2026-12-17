require "rails_helper"

RSpec.feature "Admin checks a claim" do
  context "User is logged in as a service operator" do
    before do
      @signed_in_user = sign_in_as_service_operator
    end

    scenario "User can approve a claim" do
      freeze_time do
        create(
          :journey_configuration,
          :student_loans,
          :disable_qa
        )

        submitted_claims = 2.times.map do |i|
          create(:claim, :submitted, created_at: i.days.ago)
        end

        claim_to_approve = submitted_claims.first

        click_on "Claims"

        expect(page).to have_content(claim_to_approve.reference)
        expect(page).to have_content("2 claims awaiting a decision")

        find("a[href='#{admin_claim_tasks_path(claim_to_approve)}']").click
        click_on "Approve or reject this claim"

        choose "Approve"
        fill_in "Decision notes", with: "Everything matches"
        perform_enqueued_jobs { click_on "Confirm decision" }

        expect(claim_to_approve.latest_decision.created_by).to eq(@signed_in_user)
        expect(claim_to_approve.latest_decision.notes).to eq("Everything matches")

        expect(page).to have_content("Claim has been approved successfully")
        expect(page).to_not have_content(claim_to_approve.reference)

        expect(ActionMailer::Base.deliveries.count).to eq(1)

        mail = ActionMailer::Base.deliveries.first

        expect(mail.to).to eq([claim_to_approve.email_address])
      end
    end

    scenario "they can reject a claim" do
      create(
        :journey_configuration,
        :student_loans,
        :disable_qa
      )
      submitted_claims = create_list(:claim, 2, :submitted)
      claim_to_reject = submitted_claims.first

      click_on "Claims"

      expect(page).to have_content(claim_to_reject.reference)
      expect(page).to have_content("2 claims awaiting a decision")

      find("a[href='#{admin_claim_tasks_path(claim_to_reject)}']").click
      click_on "Approve or reject this claim"

      choose "Reject"
      check "Other"
      fill_in "Decision notes", with: "TRN doesn't exist"
      perform_enqueued_jobs { click_on "Confirm decision" }

      expect(claim_to_reject.latest_decision.created_by).to eq(@signed_in_user)
      expect(claim_to_reject.latest_decision.notes).to eq("TRN doesn't exist")

      expect(page).to have_content("Claim has been rejected successfully")
      expect(page).to_not have_content(claim_to_reject.reference)

      mail = ActionMailer::Base.deliveries.last

      expect(mail.to).to eq([claim_to_reject.email_address])
    end

    scenario "User can see completed tasks" do
      ten_minutes_ago = 10.minutes.ago
      one_minute_ago = 1.minute.ago
      checking_user = create(:dfe_signin_user, given_name: "Fred", family_name: "Smith")
      uploading_user = create(:dfe_signin_user, given_name: "Trevor", family_name: "Nelson")
      qualification_task = build(:task, name: "qualifications", created_by: uploading_user, created_at: ten_minutes_ago, manual: false)
      employment_task = build(:task, name: "employment", created_by: checking_user, created_at: ten_minutes_ago, updated_at: one_minute_ago, passed: false, manual: true)
      claim_with_tasks = create(:claim, :submitted, tasks: [qualification_task, employment_task])
      visit admin_claim_tasks_path(claim_with_tasks)

      expect(page).to have_css("nav[aria-label='Claim sections'] ul.govuk-tabs__list")
      expect(page).to have_no_css("nav[aria-label='Claim sections'] [role='presentation']")
      expect(page).to have_css("nav[aria-label='Page navigation'] a.govuk-back-link")
      expect(page).to have_content("Confirm the claimant made the claim Incomplete")
      expect(page).to have_content("Check qualification information Passed")
      expect(page).to have_content("Check employment information Failed")
      expect(page).to have_link("Approve or reject this claim", href: new_admin_claim_decision_path(claim_with_tasks))

      click_on "Check qualification information"
      expect(page).to have_content("Passed")
      expect(page).to have_content("This task was performed by an automated check uploaded by #{uploading_user.full_name}")
      expect(page).to have_content(I18n.l(ten_minutes_ago))
      expect(page).not_to have_button("Save and continue")

      click_on "Back"
      click_on "Check employment information"
      expect(page).to have_content("Failed")
      expect(page).to have_content("This task was performed by #{checking_user.full_name}")
      expect(page).to have_content(I18n.l(one_minute_ago))
    end

    scenario "User can see existing decision details" do
      claim_with_decision = create(:claim, :submitted)
      create(:decision, claim: claim_with_decision, approved: true, notes: "Everything matches")

      visit admin_claim_path(claim_with_decision)

      expect(page).not_to have_button("Confirm decision")
      expect(page).to have_content("Claim decision")
      expect(page).to have_content("Approved")
      expect(page).to have_content(claim_with_decision.latest_decision.notes)
      expect(page).to have_content("Created by")
      expect(page).to have_content(@signed_in_user.full_name)
    end

    scenario "they see an error if they don't choose a Yes/No option on a check" do
      claim = create(:claim, :submitted)
      visit admin_claim_tasks_path(claim)

      click_on "Check qualification information"
      click_on "Save and continue"

      expect(page).to have_content("You must select ‘Yes’ or ‘No’")
      expect(claim.tasks.find_by(name: "qualifications")).to be_nil
    end
  end
end
