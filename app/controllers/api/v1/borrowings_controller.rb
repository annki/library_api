# frozen_string_literal: true

module Api
  module V1
    class BorrowingsController < BaseController
      def create
        result = Borrowings::CreateService.call(
          library: load_library, book_id: request.path_parameters[:book_id],
          reader_id: request.request_parameters['reader_id']
        )

        render_result(result)
      end

      def return_book
        result = Borrowings::ReturnService.call(
          library: load_library, book_id: request.path_parameters[:book_id],
          returned_at: request.request_parameters['returned_at']
        )

        render_result(result)
      end

      private

      def load_library
        Library.find(request.path_parameters[:library_id])
      end

      def render_result(result)
        if result.success?
          render json: { data: result.data.as_json(only: %i[id book_id reader_id borrowed_at due_on returned_at]) },
                 status: result.code
        else
          render json: { errors: result.errors }, status: result.code
        end
      end
    end
  end
end
