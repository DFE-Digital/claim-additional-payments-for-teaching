module Dqt
  class Subject < Object
    # name
    # reference

    def eligible_stri_subject_by_name?
      eligible_subject_names = Dqt::Matchers::TargetedRetentionIncentivePayments::ELIGIBLE_ITT_SUBJECTS.values.flatten.map(&:downcase)
      eligible_subject_names.include?(name.downcase)
    end

    def eligible_stri_subject_by_code?
      eligible_subject_codes = Policies::TargetedRetentionIncentivePayments::DqtRecord::ELIGIBLE_CODES.map(&:downcase)
      eligible_subject_codes.include?(reference.downcase)
    end
  end
end
