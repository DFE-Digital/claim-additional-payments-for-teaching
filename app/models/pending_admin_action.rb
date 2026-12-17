class PendingAdminAction < ApplicationRecord
  ACTION_TYPES = %w[
    upload_payment_confirmation
    run_payroll
    amend_claim_bank_details
  ].freeze

  TITLES = {
    "upload_payment_confirmation" => "Upload payment confirmation report",
    "run_payroll" => "Run payroll",
    "amend_claim_bank_details" => "Amend claim bank details"
  }.freeze

  STATUSES = %w[pending approved rejected cancelled completed].freeze
  DECISIONS = %w[approved rejected cancelled].freeze

  belongs_to :requested_by, class_name: "DfeSignIn::User"
  belongs_to :approved_by, class_name: "DfeSignIn::User", optional: true

  has_one_attached :file

  scope :pending, -> { where(status: "pending") }
  scope :approved, -> { where(status: "approved") }
  scope :actionable_for, ->(admin) {
    pending.or(approved.where(requested_by: admin))
  }

  validates :action_type, presence: true, inclusion: {in: ACTION_TYPES}
  validates :title, presence: true
  validates :status, inclusion: {in: STATUSES}
  validate :title_matches_action_type, :no_active_duplicate_request

  def update_status_for(decision, acting_admin)
    case decision
    when "approved"
      approve!(acting_admin)
    when "rejected"
      reject!(acting_admin)
    when "cancelled"
      cancel!(acting_admin)
    else
      errors.add(:base, "Invalid action decision")
      return false
    end

    true
  end

  def approve!(approver)
    update_status!("approved", from: "pending") do
      raise ArgumentError, "The action must be approved by a different administrator" if requested_by_id == approver.id
      self.approved_by = approver
      self.approved_at = Time.current
    end
  end

  def reject!(rejecting_admin)
    update_status!("rejected", from: "pending") do
      raise ArgumentError, "The requester cannot reject their own action" if requested_by_id == rejecting_admin.id
      self.approved_by = rejecting_admin
      self.approved_at = Time.current
    end
  end

  def cancel!(requester)
    update_status!("cancelled", from: %w[pending approved]) do
      raise ArgumentError, "Only the original requester can cancel this action" unless requested_by_id == requester.id
    end
  end

  def complete!
    update_status!("completed", from: "approved")
  end

  private

  def update_status!(new_status, from:)
    with_lock do
      unless Array(from).include?(status)
        raise ArgumentError, "This action can no longer be #{new_status}"
      end

      yield if block_given?
      update!(status: new_status)
      file.purge_later if file.attached? && %w[rejected cancelled completed].include?(new_status)
    end
  end

  def title_matches_action_type
    return if TITLES[action_type] == title

    errors.add(:title, "does not match action type")
  end

  def no_active_duplicate_request
    return unless %w[pending approved].include?(status)

    active_requests = PendingAdminAction
      .where(requested_by_id:, action_type:)
      .where(status: %w[pending approved])

    active_requests = resource_id.nil? ? active_requests.where(resource_id: nil) : active_requests.where(resource_id:)
    active_requests = active_requests.where.not(id:) if persisted?

    errors.add(:base, "An active request already exists for this action") if active_requests.exists?
  end
end
