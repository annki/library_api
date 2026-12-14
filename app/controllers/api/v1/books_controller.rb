# frozen_string_literal: true

module Api
  module V1
    class BooksController < BaseController
      rescue_from ActiveRecord::StatementInvalid, with: :render_retrieval_failed
      rescue_from ActiveRecord::ConnectionNotEstablished, ActiveRecord::ConnectionFailed,
                  with: :render_database_unavailable

      def index
        library = load_library
        result = Books::ListService.call(library: library)

        render json: { data: result.data }, status: :ok
      end

      def show
        result = Books::ShowService.call(library: load_library, book_id: request.path_parameters[:id])

        render json: { data: result.data }, status: :ok
      end

      def create
        envelope = book_payload
        unless envelope.is_a?(ActionController::Parameters)
          return render_error('invalid_request', 'book must be an object', field: 'book', status: :bad_request)
        end

        library = load_library
        attributes = envelope.to_unsafe_h.slice('bid', 'title', 'author')
        result = Books::CreateService.call(library: library, attributes: attributes)

        if result.success?
          render json: { data: result.data }, status: :created
        else
          render json: { errors: result.errors }, status: :unprocessable_content
        end
      end

      def destroy
        library = load_library
        Books::DeleteService.call(library: library, book_id: request.path_parameters[:id])

        head :no_content
      end

      private

      def load_library
        Library.find(request.path_parameters[:library_id])
      end

      def render_database_unavailable
        render_error('database_unavailable', 'Book collection is temporarily unavailable', status: :service_unavailable)
      end

      def render_retrieval_failed
        render_error('retrieval_failed', 'Unable to retrieve book collection', status: :internal_server_error)
      end

      def book_payload
        ActionController::Parameters.new(request.request_parameters)[:book]
      end
    end
  end
end
