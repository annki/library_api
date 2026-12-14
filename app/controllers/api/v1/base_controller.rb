# frozen_string_literal: true

module Api
  module V1
    class BaseController < ActionController::API
      wrap_parameters false
      before_action :ensure_json_response
      before_action :ensure_json_request

      rescue_from ActionDispatch::Http::Parameters::ParseError, with: :invalid_json
      rescue_from ActiveRecord::RecordNotFound, with: :resource_not_found

      private

      def ensure_json_request
        return unless request.post? || request.get_header('CONTENT_LENGTH').to_i.positive? ||
                      request.get_header('HTTP_TRANSFER_ENCODING').present?

        unless request.media_type == 'application/json'
          return render_error('unsupported_media_type', 'Content-Type must be application/json',
                              status: :unsupported_media_type)
        end

        request.request_parameters
      end

      def ensure_json_response
        return if request.get_header('HTTP_ACCEPT').blank? || request.accepts.any? do |type|
          type == Mime[:json] || type == Mime::ALL
        end

        render_error('not_acceptable', 'Accept must allow application/json', status: :not_acceptable)
      end

      def render_error(code, message, status:, field: nil)
        render json: { errors: [{ code: code, field: field, message: message }] }, status: status
      end

      def invalid_json
        render_error('invalid_request', 'Request must contain valid JSON', status: :bad_request)
      end

      def resource_not_found(error)
        field = { 'Library' => 'library_id', 'Book' => 'book_id', 'Reader' => 'reader_id',
                  'Borrowing' => 'borrowing_id' }.fetch(error.model, nil)
        render_error('not_found', 'Resource not found in the specified library', field: field,
                                                                                 status: :not_found)
      end
    end
  end
end
