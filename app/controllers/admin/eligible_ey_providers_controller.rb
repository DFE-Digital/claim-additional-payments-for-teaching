module Admin
  class EligibleEyProvidersController < BaseAdminController
    permissions \
      show: "service_csv_uploads.read",
      create: "service_csv_uploads.write"

    before_action :ensure_service_operator, unless: :admin_permissions_enabled?

    helper_method :journey_configuration

    rate_limit(
      to: 1,
      within: 30.seconds,
      only: :create,
      with: -> do
        redirect_to(
          edit_admin_journey_configuration_path(
            journey_configuration
          ),
          alert: "Too many requests"
        )
      end
    )

    def create
      @upload_form = EligibleEyProvidersForm.new(upload_params, admin_user)

      if @upload_form.invalid?
        render "admin/journey_configurations/edit"
      else
        @upload_form.run_import!
        flash[:notice] = @upload_form.importer.results_message

        redirect_to edit_admin_journey_configuration_path(journey_configuration)
      end
    end

    def show
      send_data Policies::EarlyYearsPayments::EligibleEyProvider.csv,
        type: "text/csv",
        filename: "eligible_early_years_providers.csv"
    end

    private

    def journey_configuration
      @journey_configuration ||= Journeys::Configuration.find_by(
        routing_name: Journeys::EarlyYearsPayment::Provider::Authenticated.routing_name
      )
    end

    def upload_params
      params.require(:eligible_ey_providers_upload).permit(:file)
    end
  end
end
