module Admin
  class StaticPagesController < BaseAdminController
    skip_before_action :ensure_permitted

    def accessibility_statement
    end

    def cookies_page
    end
  end
end
