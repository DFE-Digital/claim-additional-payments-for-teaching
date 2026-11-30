class Admin::AmendmentForm
  AMENDABLE_CLAIM_ATTRIBUTES = %i[
    national_insurance_number
    date_of_birth
    email_address
    mobile_number
    student_loan_plan
    has_student_loan
    bank_sort_code
    bank_account_number
    building_society_roll_number
    address_line_1
    address_line_2
    address_line_3
    address_line_4
    postcode
    practitioner_email_address
  ].freeze

  extend ActiveModel::Callbacks

  define_model_callbacks :validation

  include ActiveModel::Model
  include ActiveModel::Attributes
  include ActiveRecord::AttributeAssignment

  attr_reader :claim
  attr_reader :admin_user
  attr_reader :amendment

  attribute :teacher_reference_number, :string
  attribute :national_insurance_number, :string
  attribute :email_address, :string
  attribute :mobile_number, :string
  attribute :date_of_birth, :date
  attribute :student_loan_plan, :string
  attribute :banking_name, :string
  attribute :bank_sort_code, :string
  attribute :bank_account_number, :string
  attribute :address_line_1, :string
  attribute :address_line_2, :string
  attribute :address_line_3, :string
  attribute :address_line_4, :string
  attribute :postcode, :string
  attribute :award_amount, :decimal
  attribute :notes, :string

  before_validation :normalise_bank_sort_code
  before_validation :nilify_student_loan_repayment_plan

  validates :teacher_reference_number,
    length: {
      is: 7,
      allow_blank: true,
      message: "Teacher reference number must be 7 digits"
    }

  validates :national_insurance_number,
    length: {
      maximum: 9,
      message: "National Insurance number must be 9 characters or fewer"
    }

  validates :email_address,
    presence: {
      message: "Enter an email address"
    }

  validates :email_address,
    email_address_format: {
      message: "Email address must be in the correct format"
    },
    length: {
      maximum: Rails.application.config.email_max_length,
      message: "Email address must be less than %{length} characters"
    },
    if: -> { email_address.present? }

  validates :mobile_number,
    mobile_number_format: {
      message: "Mobile number must be in the correct format"
    },
    if: -> { mobile_number.present? }

  validates :address_line_1,
    :address_line_2,
    :address_line_3,
    :address_line_4,
    length: {
      maximum: 100,
      message: "Address lines must be 100 characters or fewer"
    }

  validates :postcode,
    length: {
      maximum: 11,
      message: "Postcode must be 11 characters or fewer"
    }

  validates :date_of_birth,
    presence: {
      message: "Enter a date of birth"
    }

  validates :banking_name,
    presence: {
      message: "Enter a name on the account"
    }

  validates :bank_account_number,
    presence: {
      message: "Enter an account number"
    }

  validates :bank_sort_code,
    presence: {
      message: "Enter a bank sort code"
    }

  validates :notes,
    presence: {
      message: "Enter a message to explain why you are making this amendment"
    }

  validates :banking_name,
    comparison: {
      equal_to: ->(form) { form.claim.banking_name },
      message: "You do not have permission to change the banking name"
    },
    if: proc { |form| form.field_disabled?(:banking_name) }

  validates :bank_sort_code,
    comparison: {
      equal_to: ->(form) { form.claim.bank_sort_code },
      message: "You do not have permission to change the bank sort code"
    },
    if: proc { |form| form.field_disabled?(:bank_sort_code) }

  validates :bank_account_number,
    comparison: {
      equal_to: ->(form) { form.claim.bank_account_number },
      message: "You do not have permission to change the bank account number"
    },
    if: proc { |form| form.field_disabled?(:bank_account_number) }

  validates :award_amount,
    comparison: {
      equal_to: ->(form) { form.claim.award_amount },
      message: "Award amount cannot be changed for this policy"
    },
    unless: :show_award_amount?

  validates :admin_user,
    presence: true

  validate :validate_changes_present

  validate :bank_sort_code_must_be_six_digits
  validate :bank_account_number_must_be_eight_digits

  def self.form_for_claim(claim)
    case claim.policy
    when Policies::FurtherEducationPayments
      Admin::Amendments::FurtherEducationPaymentsForm
    when Policies::EarlyYearsPayments
      Admin::Amendments::EarlyYearsPaymentsForm
    else
      self
    end
  end

  def self.amendable_attributes(claim:, admin_user:)
    instance = new(claim:, admin_user:)
    instance.amendable_attributes
  end

  def field_disabled?(field)
    amendable_attributes.exclude?(field)
  end

  def amendable_attributes
    array = AMENDABLE_CLAIM_ATTRIBUTES + claim.policy::Eligibility::AMENDABLE_ATTRIBUTES + [:notes]

    set = Set.new(array)

    if bank_account_details_editable?
      set << :bank_sort_code
      set << :bank_account_number
    else
      set.delete :bank_sort_code
      set.delete :bank_account_number
    end

    if banking_name_editable?
      set << :banking_name
    else
      set.delete :banking_name
    end

    set.to_a
  end

  def initialize(claim:, admin_user:, params: {})
    @claim = claim
    @admin_user = admin_user

    super(params)
  end

  def assign_attributes(params)
    super(
      params.reverse_merge(
        teacher_reference_number: claim.eligibility.teacher_reference_number,
        national_insurance_number: claim.national_insurance_number,
        email_address: claim.email_address,
        mobile_number: claim.mobile_number,
        date_of_birth: claim.date_of_birth,
        student_loan_plan: claim.student_loan_plan,
        banking_name: claim.banking_name,
        bank_sort_code: claim.bank_sort_code,
        bank_account_number: claim.bank_account_number,
        address_line_1: claim.address_line_1,
        address_line_2: claim.address_line_2,
        address_line_3: claim.address_line_3,
        address_line_4: claim.address_line_4,
        postcode: claim.postcode,
        award_amount: claim.award_amount
      )
    )
  rescue ActiveRecord::MultiparameterAssignmentErrors
    self.date_of_birth = nil
  end

  def valid?
    run_callbacks :validation do
      super
    end
  end

  def student_loan_plan_options
    options = Claim::STUDENT_LOAN_PLAN_OPTIONS.map do |option|
      OpenStruct.new(id: option, name: option.humanize)
    end

    options.prepend OpenStruct.new(id: nil, name: nil)

    options
  end

  def show_award_amount?
    return true if claim.policy == Policies::StudentLoans

    claim.policy::Eligibility::AMENDABLE_ATTRIBUTES.include?(:award_amount)
  end

  def save
    return false unless valid?

    Claim.transaction do
      amendment = claim.amendments.build(**amendment_attributes)
      amendment.claim_changes = change_hash
      amendment.save!

      @amendment = amendment

      eligibility.assign_attributes(eligibility_attributes)
      eligibility.save!

      claim.assign_attributes(claim_attributes)
      if amendable_attributes.include?(:award_amount)
        claim.award_amount = award_amount
      end
      claim.save!

      AutomatedChecks::ClaimVerifiers::MatchingClaims.new(claim: claim).perform

      Event.create(claim: claim, name: "claim_amendment", actor: admin_user, entity: amendment)

      amendment.persisted?
    end

    true
  end

  private

  def normalised_bank_detail(bank_detail)
    bank_detail&.gsub(/\s|-/, "")
  end

  def bank_sort_code_must_be_six_digits
    errors.add(:bank_sort_code, "Sort code must be 6 digits") if bank_sort_code.present? && normalised_bank_detail(bank_sort_code) !~ /\A\d{6}\z/
  end

  def bank_account_number_must_be_eight_digits
    errors.add(:bank_account_number, "Account number must be 8 digits") if bank_account_number.present? && normalised_bank_detail(bank_account_number) !~ /\A\d{8}\z/
  end

  def nilify_student_loan_repayment_plan
    if student_loan_plan == ""
      self.student_loan_plan = nil
    end
  end

  def normalise_bank_sort_code
    return if bank_sort_code.nil?

    self.bank_sort_code = bank_sort_code.gsub(/\s|-/, "")
  end

  # { "attribute1" => [before, after], "attribute2" => [before, after] }
  def change_hash
    hash = {}

    claim_attributes.each do |attr, new_value|
      old_value = claim.public_send(attr)
      hash[attr] = [old_value, new_value]
    end

    eligibility_attributes.each do |attr, new_value|
      old_value = claim.eligibility.public_send(attr)
      hash[attr] = [old_value, new_value]
    end

    hash.reject! do |attr, array|
      array[0] == array[1] || (array[0].blank? && array[1].blank?)
    end

    hash
  end

  def validate_changes_present
    if change_hash.blank?
      errors.add(:base, "To amend the claim you must change at least one value")
    end
  end

  def amendment_attributes
    hash = attributes.slice("notes")
    hash["created_by"] = admin_user
    hash
  end

  def claim_attributes
    hash = attributes.slice(*AMENDABLE_CLAIM_ATTRIBUTES.map(&:to_s))

    if banking_name_editable?
      hash[:banking_name] = banking_name
    end

    hash
  end

  def eligibility_attributes
    attributes.slice(*claim.policy::Eligibility::AMENDABLE_ATTRIBUTES.map(&:to_s))
  end

  def eligibility
    claim.eligibility
  end

  def bank_account_details_editable?
    admin_permitted?("bank_account_details.write")
  end

  def banking_name_editable?
    admin_permitted?("banking_name.write")
  end

  def admin_permitted?(permission)
    if FeatureFlag.enabled?(:admin_permissions)
      admin_user.permitted?(permission)
    else
      admin_user.is_service_admin?
    end
  end
end
