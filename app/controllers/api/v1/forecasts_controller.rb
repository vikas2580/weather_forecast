module Api
  module V1
    class ForecastsController < ApplicationController
      require 'httparty'

      def create
        address = params[:address]&.strip
        zip = extract_zip(address) || params[:zip]&.strip

        unless zip.present? && zip.match?(/\A\d{5}\z/)
          return render json: { error: 'Please provide a valid 5-digit ZIP code' }, status: :bad_request
        end

        begin
          result = WeatherClient.fetch_forecast_by_zip(zip)
          render json: result, status: :ok
        rescue WeatherClient::Error => e
          render json: { error: e.message }, status: e.message.match?(/city not found/i) ? :not_found : :service_unavailable
        end
      end

      private

      def extract_zip(text)
        return unless text
        match = text.match(/\b\d{5}\b/)
        match[0] if match
      end
    end
  end
end