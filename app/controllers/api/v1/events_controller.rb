module Api
  module V1
    class EventsController < BaseController
      before_action :authenticate_api_key!

      def create
        # Validate that we have the minimum required fields before trying deduplication
        if event_params[:name].blank?
          event = Event.new(event_params)
          event.valid? # Trigger validations
          render json: {
            error: "Validation failed",
            errors: event.errors.full_messages
          }, status: :unprocessable_entity
          return
        end

        event = Event.create_with_deduplication!(event_params)

        # Process the event asynchronously
        event.process! if event.pending?

        render json: {
          success: true,
          event: {
            id: event.event_id,
            name: event.name,
            status: event.status,
            received_at: event.received_at.iso8601
          }
        }, status: :created
      rescue ArgumentError => e
        render json: {
          error: "Bad request",
          message: e.message
        }, status: :bad_request
      rescue ActiveRecord::RecordInvalid => e
        render json: {
          error: "Validation failed",
          errors: e.record.errors.full_messages
        }, status: :unprocessable_entity
      end

      private

      def event_params
        params.permit(:id, :name, :app_id, data: {}).tap do |p|
          # Map 'id' to 'event_id' for consistency
          p[:event_id] = p.delete(:id) if p.key?(:id)

          # Don't set event_id to nil if not provided - let create_with_deduplication handle it

          # Ensure we have other fields
          p[:name] ||= params[:name]
          p[:data] ||= params.fetch(:data, {})
          p[:app_id] ||= DurableSteps.configuration.app_id
        end
      end
    end
  end
end
