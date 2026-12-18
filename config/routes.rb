Rails.application.routes.draw do
  # For details on the DSL available within this file, see http://guides.rubyonrails.org/routing.html
  if Rails.env.enable_home_components?
    root to: "components#home"
  else
    root to: redirect(Rails.application.config.guidance_url)
  end

  get "/claim/auth/tid/callback", to: "omniauth_callbacks#callback"
  get "/auth/failure", to: "omniauth_callbacks#failure"
  get "/auth/onelogin", to: "omniauth_callbacks#onelogin"
  if OneLogin::Config.instance.bypass?
    post "/auth/onelogin", to: "omniauth_callbacks#onelogin"
    post "/auth/onelogin_identity", to: "omniauth_callbacks#onelogin"
  end

  delete "deauth/onelogin", to: "deauth#onelogin"
  get "deauth/onelogin/callback", to: "deauth#onelogin_callback"
  post "deauth/onelogin/back-channel", to: "deauth#onelogin_back_channel"

  # /early-career-payments is now retired - redirect old urls to a gov page
  get "early-career-payments(/*anything)", to: redirect("https://www.gov.uk/government/collections/additional-payments-for-teaching-eligibility-and-payment-details")

  get "additional-payments(/*anything)", to: redirect("/targeted-retention-incentive-payments/landing-page")

  # setup a simple healthcheck endpoint for monitoring purposes
  get "/healthcheck", to: proc { [200, {}, ["OK"]] }

  # Used to constrain claim journey routing so only slugs
  # that are part of a journey's slug sequence are routed.
  restrict_to_sequence_slugs = Class.new {
    attr_reader :journey

    def initialize(journey)
      @journey = journey
    end

    def matches?(request)
      request.path_parameters[:journey] == journey.routing_name && journey.slug_sequence::SLUGS.include?(request.path_parameters[:slug])
    end
  }

  scope path: ":journey", constraints: {journey: "early-years-teachers-recognition-payments"} do
    get "methodology", to: "static_pages#methodology_page", as: :eytfi_methodology
    get "good-practice", to: "static_pages#good_practice_page", as: :eytfi_good_practice
    get "claim-cancelled", to: "static_pages#claim_cancelled", as: :claim_cancelled
  end

  # Define routes that are specific to each journey's page sequence
  Journeys.all.each do |journey|
    constraints(restrict_to_sequence_slugs.new(journey)) do
      scope path: ":journey" do
        resources :claims, only: [:show, :update], param: :slug, path: "/"
      end
    end
  end

  # Define the generic routes that aren't specific to any given journey
  scope path: ":journey", constraints: {journey: %r{#{Journeys.all.map(&:routing_name).join("|")}}} do
    get "claim", as: :new_claim, to: "claims#new"
    post "claim", as: :claims, to: "claims#create"
    get "existing-session", as: :existing_session, to: "claims#existing_session"
    post "start-new", to: "claims#start_new", as: :start_new
    get "signed-out", to: "claims#signed_out"

    %w[terms_conditions contact_us accessibility_statement].each do |page_name|
      get page_name.dasherize, to: "static_pages##{page_name}", as: page_name
    end

    get "cookies", to: "static_pages#cookies_page"

    resource :cookies, only: [:update] do
      collection do
        post "accept"
        post "reject"
        post "hide"
      end
    end

    resources :unsubscribe,
      path: "/unsubscribe/:resource_class",
      constraints: {resource_class: /reminders/},
      only: [:create, :show]

    scope constraints: {journey: %r{#{Journeys.all.select(&:uses_reminders?).map(&:routing_name).join("|")}}} do
      resources :reminders,
        only: [:show, :update],
        param: :slug,
        controller: "reminders",
        constraints: {
          slug: %r{#{Journeys::Reminders::SlugSequence::SLUGS.join("|")}}
        }
    end

    scope constraints: {journey: %r{#{Journeys.all.select(&:uses_feedback?).map(&:routing_name).join("|")}}} do
      resources :feedback,
        only: [:show, :update],
        param: :slug,
        controller: "feedback",
        constraints: {
          slug: %r{#{Journeys::Feedbacks::SlugSequence::SLUGS.join("|")}}
        }
    end

    scope constraints: {journey: /early-years-payment/} do
      get "guidance", to: "journeys/early_years_payment/provider/start/static_pages#guidance", as: :guidance
      get "consent-form", to: "journeys/early_years_payment/provider/start/static_pages#consent_form"
    end

    scope constraints: {journey: "further-education-payments-provider"} do
      get "auth/callback", to: "omniauth_callbacks#callback"
      get "auth/sign-out", to: "omniauth_callbacks#sign_out"
    end

    scope constraints: {journey: "early-years-teachers-financial-incentive-payments"} do
      if TeacherAuth::Config.instance.bypass? || Rails.env.test?
        post "bypass-auth/teacher", to: "journeys/early_years_teachers_financial_incentive_payments/bypass_auth#callback"
      end

      get "auth/teacher/callback", to: "journeys/early_years_teachers_financial_incentive_payments/auth#callback"
      get "auth/failure", to: "journeys/early_years_teachers_financial_incentive_payments/auth#failure"
    end

    scope constraints: {journey: "targeted-retention-incentive-payments"} do
      if TeacherAuth::SchoolConfig.instance.bypass? || Rails.env.test?
        post "bypass-auth/teacher_school", to: "journeys/school_targeted_retention_incentive_payments/bypass_auth#callback"
      end

      get "auth/teacher_school/callback", to: "journeys/school_targeted_retention_incentive_payments/auth#callback"
      get "auth/failure", to: "journeys/school_targeted_retention_incentive_payments/auth#failure"
    end

    scope path: "/", constraints: {journey: Regexp.new(Journeys.all.map(&:routing_name).join("|"))} do
      get "landing-page", to: "static_pages#landing_page", as: :landing_page
    end

    scope constraints: {journey: "student-loans"} do
      if TeacherAuth::StudentLoansConfig.instance.bypass?
        post(
          "bypass-auth/teacher",
          to: "journeys/teacher_student_loan_reimbursement/bypass_auth#callback"
        )
      end

      get "auth/teacher_student_loans/callback", to: "journeys/teacher_student_loan_reimbursement/auth#callback"
      get "auth/failure", to: "journeys/teacher_student_loan_reimbursement/auth#failure"
    end
  end

  constraints lambda { |req| req.format == :json } do
    defaults format: :json do
      resources :school_search, only: [:create]

      namespace :journeys do
        namespace :early_years_teachers_financial_incentive_payments do
          resources :nursery_searches, only: [:create]
        end
      end
    end
  end

  if Rails.env.development? || Rails.env.test? ||
      Rails.env.review_app_like? ||
      ENV["ENVIRONMENT_NAME"] == "test"
    get "/testdata", to: "test_data#index", as: :test_data
    get "/testdata/download/:file_key", to: "test_data#download", as: :test_data_download
  end

  namespace :admin do
    get "/", to: "page#index", as: :root

    mount MissionControl::Jobs::Engine, at: "/jobs"

    resources :my_claims, only: [:show], path: "my-claims"

    resource :service_overview, only: [:show], path: "service-overview"

    get "/auth/sign-in" => "auth#sign_in", :as => :sign_in
    get "/auth/sign-out" => "auth#sign_out", :as => :sign_out

    # DfE Sign-in OpenID routes
    get "/auth/callback", to: "auth#callback"
    get "/auth/failure", to: "auth#failure"

    if DfeSignIn::Config.instance.bypass?
      post "/auth/developer/callback", to: "auth#bypass_callback", as: :dfe_sign_in_bypass_callback
    end

    resources :claims, only: [:index, :show] do
      resources :tasks, only: [:index, :show, :create, :update], param: :name, constraints: {name: %r{#{Task::NAMES.join("|")}}} do
        resources :notes, only: [:create]
      end
      resources :decisions, only: [:create, :new, :index] do
        resources :undos, only: [:create, :new], controller: "decisions_undo"
      end
      resources :amendments, only: [:index, :new, :create]
      resources :notes, only: [:index, :create]
      resources :events, only: [:index]
      resources :topups, only: [:new, :create, :destroy] do
        get :remove, on: :member
      end
      resources :payments, only: [:index]
      get "search", on: :collection
      patch "hold"
      patch "unhold"
      resource :employment_history, only: [], module: :claims do
        resources :employments, only: [:new, :create, :destroy], module: :employment_history
      end

      namespace :further_education_payments do
        resources :provider_verification_emails, only: [:create]
      end

      resource :assignments, only: [:show, :update], path: "assignment"
    end

    resources :task_lists, only: [:index]

    resources :qualification_report_uploads, only: [:new, :create]
    resources :dqt_higher_education_qualification_uploads, only: [:new, :create]
    resources :school_workforce_census_data_uploads, only: [:new, :create]
    resources :student_loans_data_uploads, only: [:new, :create]
    resources :tps_data_uploads, only: [:new, :create]
    resources :fraud_risk_csv_uploads, only: [:new, :create]
    resource :fraud_risk_csv_download, only: :show

    resources :payroll_runs, only: [:index, :new, :create, :show, :destroy] do
      resources :payment_confirmation_report_uploads, only: [:new, :create]
      resource :download, only: [:new, :create, :show], controller: "payroll_run_downloads"
      resources :payments, only: [:destroy] do
        get :remove, on: :member
      end
    end

    resources :pending_admin_actions, only: [:index, :destroy] do
      patch :update, on: :member
    end

    resource :payroll_projection, only: :show

    resources :payments, only: :show

    resources :journey_configurations, only: [:index, :edit, :update], path: "journey-configurations"
    resource :feature_flags, only: [:update], path: "feature-flags"
    resources :file_uploads, only: [:show], path: "file-uploads"
    resources :targeted_retention_incentive_payments_awards, only: [:index, :create]
    resource :eligible_ey_providers, only: [:create, :show], path: "eligible-early-years-providers"
    resource :eligible_fe_providers, only: [:create, :show], path: "eligible-further-education-providers"
    resource :eligible_eytfi_providers, only: [:create, :show]
    resources :reports, only: [:index, :show]

    resources :early_years_providers, only: [:index]

    resources :claimant_flags_csv_uploads, only: [:new, :create]
    resource :claimant_flags_csv_download, only: :show
    namespace :further_education_payments do
      resource :flagged_providers_csv, only: [:update]
    end

    resources :service_access_links, only: [:create, :show]

    get "refresh-session", to: "sessions#refresh", as: :refresh_session

    patch "allocate/:id", to: "allocations#allocate", as: :allocate
    delete "allocate/:id", to: "allocations#deallocate", as: :deallocate
    patch "bulk_allocate", to: "allocations#bulk_allocate"
    patch "bulk_deallocate", to: "allocations#bulk_deallocate"

    get "accessibility-statement", to: "static_pages#accessibility_statement"
    get "cookies", to: "static_pages#cookies_page"

    resource :cookies, only: [:update] do
      collection do
        post "accept"
        post "reject"
        post "hide"
      end
    end

    resources :components, only: :index

    namespace :components do
      resources :landing_page_journeys, path: "landing-page-journeys", only: :index
      resources :testing_personas, path: "testing-personas", only: %i[index show], param: :journey
      resource :journey_preview, path: "open", only: :show
    end
  end

  namespace :further_education_payments, path: "further-education-payments" do
    namespace :providers do
      resource :session, only: %i[new destroy]
      resources :authorisation_failures, only: [:show], param: :reason
      resources :claims, only: %i[index] do
        resource :verification, only: %i[show edit update], module: :claims
        resource :information, only: %i[show], module: :claims
      end
      resources :verified_claims, path: "verified-claims", only: %i[index show]
    end
  end

  match(
    "/further-education-payments-provider/landing-page",
    to: "further_education_payments/providers/claims#index",
    via: :all
  )

  # We still want to know about 404s in case of missing a route, but silence a whitelist instead to reduce error noise
  # This is not exhastive, so add more if there are obvious requests to ignore

  # 404 - extensions we don't expect
  match "*path", to: "application#handle_unwanted_requests", via: :all, constraints: lambda { |req|
    req.path =~ %r{\.(axd|asp|aspx|cgi|htm|html|php|php7|pl|txt|xml)$}i
  }

  # 404 - folders
  match "*path", to: "application#handle_unwanted_requests", via: :all, constraints: lambda { |req|
    req.path =~ %r{^/\.git/config$}i ||
      req.path =~ %r{^/cgi-bin}i ||
      req.path =~ %r{^/webui}i
  }

  # 404 - hard-coded apple icons - gov uk seems to 404 these as well
  match "*path", to: "application#handle_unwanted_requests", via: :all, constraints: lambda { |req|
    req.path =~ %r{^/apple-touch-icon(-120x120)?(-precomposed)?\.png$}i
  }

  # 404 - wordpress
  match "*path", to: "application#handle_unwanted_requests", via: :all, constraints: lambda { |req|
    req.path =~ %r{^/(wordpress|wp)}i
  }

  # 400 - any head requests
  match "*path", to: "application#handle_unwanted_requests", via: :head

  # 404 - root requests
  options "/", to: "application#handle_unwanted_requests"
end
