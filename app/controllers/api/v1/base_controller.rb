module Api
  module V1
    class BaseController < ActionController::API
      rescue_from StandardError, with: :handle_error
      rescue_from ActiveRecord::RecordNotFound, with: :not_found
      rescue_from ActiveRecord::RecordInvalid, with: :unprocessable_entity

      private

      def handle_error(exception)
        Rails.logger.error "API Error: #{exception.class} - #{exception.message}"
        Rails.logger.error exception.backtrace.join("\n")

        render json: {
          error: "Internal server error",
          message: Rails.env.development? ? exception.message : "Something went wrong"
        }, status: :internal_server_error
      end

      def not_found
        render json: {error: "Not found"}, status: :not_found
      end

      def unprocessable_entity(exception)
        render json: {
          error: "Validation failed",
          errors: exception.record.errors.full_messages
        }, status: :unprocessable_entity
      end

      def authenticate_api_key!
        api_key = request.headers["X-API-Key"] || params[:key]

        unless valid_api_key?(api_key)
          render json: {error: "Invalid or missing API key"}, status: :unauthorized
        end
      end

      def valid_api_key?(key)
        return false if key.blank?

        # For now, check against configured API key
        # In production, this could check against a database of API keys
        key == DurableSteps.configuration.api_key
      end
    end
  end
end
