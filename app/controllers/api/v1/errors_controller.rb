# frozen_string_literal: true

module Api
  module V1
    class ErrorsController < BaseController
      def not_found
        render_error('route_not_found',
                     'API route not found; use a library-scoped path under /api/v1/libraries/:library_id', status: :not_found)
      end
    end
  end
end
