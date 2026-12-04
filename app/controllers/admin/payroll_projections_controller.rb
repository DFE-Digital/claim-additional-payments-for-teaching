module Admin
  class PayrollProjectionsController < BaseAdminController
    def show
      @projection = Payroll::Projection.new
    end
  end
end
