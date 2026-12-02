class ClaimsController < BasePublicController
  before_action :set_cache_headers
  before_action :check_whether_closed_for_submissions, if: :current_journey_routing_name
  before_action :create_session_if_skip_landing_page, if: :skip_landing_page?
  before_action :add_answers_to_sentry_context, only: [:show, :update]
  before_action :add_session_info_to_logs, only: [:show, :update]
  before_action :send_unstarted_claimants_to_the_start, if: :send_to_start?

  def create_session_if_skip_landing_page
    journey_session || create_journey_session!
  end

  before_action :check_page_is_authorised, only: [:show]
  before_action :check_page_is_permissible, only: [:show]
  before_action :set_backlink_path, only: [:show, :update]
  before_action :check_claim_not_in_progress, only: [:new]
  before_action :clear_claim_session, only: [:new]
  before_action :prepend_view_path_for_journey
  before_action :persist_claim, only: [:new, :create]
  before_action :handle_magic_link, only: [:new], if: -> { journey.start_with_magic_link? }
  before_action :sign_out, only: [:signed_out]

  # ordering of these includes is important
  # moving them elsewhere will likely cause issues
  include FormSubmittable

  def start_new
    return redirect_to existing_session_path, alert: t("session.errors.select_continue_or_start_a_new_eligibility_check") unless params[:start_new_claim].present?

    if ActiveModel::Type::Boolean.new.cast(params[:start_new_claim]) == true
      clear_claim_session
      redirect_to(new_claim_path(current_journey_routing_name))
    else
      redirect_to(
        claim_path(current_journey_routing_name, navigator.furthest_permissible_slug)
      )
    end
  end

  def signed_out
    case params[:reason]
    when "fe-no-work-email-access"
      render "signed_out_fe_no_work_email_access"
    when nil
      render
    end
  end

  private

  def sign_out
    session.destroy
    @journey_session = nil
  end

  class NullJourneySession < Struct.new(:journey_class); end

  def navigator
    @navigator ||= Journeys::Navigator.new(
      current_slug: params[:slug],
      journey_session: journey_session || NullJourneySession.new(journey),
      params:,
      session:
    )
  end
  helper_method :navigator

  def current_slug
    params[:slug]
  end

  def set_backlink_path
    if navigator.set_backlink?
      @backlink_path = claim_path(current_journey_routing_name, navigator.previous_slug)
    end
  end

  def persist_claim
    # Setting the journey name in the session is required for omniauth
    # callbacks congtroller, as we're redirected to a generic url so we can't
    # infer the journey from the params, and for refreshing the session as that
    # hits a non namespaced url. See
    # JourneyConcern#current_journey_routing_name and
    # OmniauthCallbacksController#current_journey_routing_name for where we use
    # this session value.
    session[:current_journey_routing_name] = current_journey_routing_name

    create_journey_session!
  end

  def check_page_is_authorised
    return if admin_component_preview_enabled_for_current_journey?

    if navigator.requires_authorisation? && !navigator.authorised_slug?
      redirect_to claim_path(current_journey_routing_name, "unauthorised")
    end
  end

  def check_page_is_permissible
    return if admin_component_preview_enabled_for_current_journey?

    unless navigator.permissible_slug?
      redirect_to claim_path(current_journey_routing_name, navigator.furthest_permissible_slug)
    end
  end

  def check_claim_not_in_progress
    redirect_to(existing_session_path(journey: current_journey_routing_name)) if eligible_claim_in_progress? && !journey.start_with_magic_link?
  end

  def prepend_view_path_for_journey
    prepend_view_path("app/views/#{journey.view_path}")
  end

  def handle_magic_link
    return unless params[:code] && params[:email]

    otp = OneTimePassword::Validator.new(params[:code], secret: ROTP::Base32.encode(ENV.fetch("EY_MAGIC_LINK_SECRET") + params[:email]))

    if otp.valid?
      journey_session.answers.assign_attributes(
        provider_email_address: params[:email],
        invalid_magic_link: false
      )
    else
      journey_session.answers.assign_attributes(
        invalid_magic_link: true
      )
    end

    journey_session.save!

    redirect_to claim_path(current_journey_routing_name, navigator.furthest_permissible_slug)
  end

  def add_answers_to_sentry_context
    return unless journey_session

    Sentry.configure_scope do |scope|
      scope.set_context(
        "Journey session",
        journeys_session_id: journey_session.id
      )

      scope.set_context(
        "Journey session anwers",
        journey_session.answers.attributes_with_pii_redacted
      )

      scope.set_context(
        "Journey session steps", steps: journey_session.steps
      )
    end
  end

  def add_session_info_to_logs
    return unless journey_session

    Rails.logger.info "journey_session_id: #{journey_session.id}"
  end

  def check_whether_closed_for_submissions
    return if admin_component_preview_enabled_for_current_journey?
    return if session[:submitted_claim_id].present?

    unless journey.accessible?(access_code)
      @availability_message = journey_configuration.availability_message
      render "static_pages/closed_for_submissions", status: :service_unavailable
    end
  end

  def access_code
    return journey_session.answers.service_access_code if journey_session

    # We've been redirected from the landing page and this callback
    # is running before the new action, so we're yet to create the
    # journey session.
    answers = params[:answers]

    return unless answers.is_a?(ActionController::Parameters)

    answers[:service_access_code]
  end

  def send_unstarted_claimants_to_the_start
    redirect_to journey.start_page_url, allow_other_host: true
  end

  def skip_landing_page?
    params[:skip_landing_page] == "true"
  end

  def send_to_start?
    return false if %w[new create signed_out].include?(action_name)
    return false if navigator.current_slug == "confirmation" && session[:submitted_claim_id].present?

    !skip_landing_page? && journey_session.nil?
  end

  def set_cache_headers
    response.headers["Cache-Control"] = "no-cache, no-store, max-age=0, must-revalidate"
    response.headers["Pragma"] = "no-cache"
    response.headers["Expires"] = "Fri, 01 Jan 1990 00:00:00 GMT"
  end

  def admin_component_preview_enabled_for_current_journey?
    return false if Rails.env.production? && !Rails.env.review_app_like?
    preview = session[:admin_component_preview]
    return false unless preview.present?

    preview_data = preview.with_indifferent_access

    return false if preview_data[:journey] != current_journey_routing_name

    expires_at = preview_data[:expires_at].to_i
    return false if expires_at <= Time.zone.now.to_i

    true
  end

  private

  def eligible_claim_in_progress?
    journey_session.present? && !journey::EligibilityChecker.new(journey_session: journey_session).ineligible?
  end
end
