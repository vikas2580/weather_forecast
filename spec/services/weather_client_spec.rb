require 'rails_helper'

RSpec.describe WeatherClient, type: :service do
  describe '.fetch_forecast_by_zip' do
    let(:zip) { '48655' }
    let(:invalid_zip) { '00000' }
    let(:cache_key) { "weather_forecast_#{zip}" }
    let(:formatted_data) do
      OpenStruct.new(
        city: 'Sample City',
        temperature_c: 20.0,
        temp_min_c: 18.0,
        temp_max_c: 22.0,
        description: 'clear sky',
        fetched_at: '2025-10-09 11:05:12 UTC'
      )
    end

    before do
      allow(Time).to receive(:current).and_return(Time.parse('2025-10-09 11:05:12'))
    end

    context 'when data is not cached' do
      before do
        allow(Rails.cache).to receive(:read).with(cache_key).and_return(nil)
        allow(Rails.cache).to receive(:write).with(cache_key, instance_of(OpenStruct), expires_in: 30.minutes).and_return(true)

        allow(HTTParty).to receive(:get).and_return(
          double(body: {
            name: 'Sample City',
            main: { temp: 20, temp_min: 18, temp_max: 22 },
            weather: [{ description: 'clear sky' }]
          }.to_json, code: 200)
        )
      end

      it 'fetches data from the API and caches it' do
        result = WeatherClient.fetch_forecast_by_zip(zip)

        expect(result[:cached]).to be_falsey
        expect(result[:data].city).to eq('Sample City')
        expect(Rails.cache).to have_received(:write).with(
          cache_key,
          instance_of(OpenStruct),
          expires_in: 30.minutes
        )
      end
    end

    context 'when data is cached' do
      before do
        allow(Rails.cache).to receive(:read).with(cache_key).and_return(formatted_data)
      end

      it 'returns cached data without making an API call' do
        expect(HTTParty).not_to receive(:get)

        result = WeatherClient.fetch_forecast_by_zip(zip)

        expect(result[:cached]).to be_truthy
        expect(result[:data].city).to eq('Sample City')
      end
    end

    context 'when cache expires' do
      before do
        allow(Rails.cache).to receive(:read).with(cache_key).and_return(nil)
        allow(Rails.cache).to receive(:write).with(cache_key, instance_of(OpenStruct), expires_in: 30.minutes).and_return(true)

        allow(HTTParty).to receive(:get).and_return(
          double(body: {
            name: 'Sample City',
            main: { temp: 20, temp_min: 18, temp_max: 22 },
            weather: [{ description: 'clear sky' }]
          }.to_json, code: 200)
        )
      end

      it 'fetches new data after TTL' do
        result = WeatherClient.fetch_forecast_by_zip(zip)

        expect(result[:cached]).to be_falsey
        expect(result[:data].city).to eq('Sample City')
        expect(Rails.cache).to have_received(:write).with(
          cache_key,
          instance_of(OpenStruct),
          expires_in: 30.minutes
        )
      end
    end

    context 'when ZIP code is invalid' do
      let(:invalid_cache_key) { "weather_forecast_#{invalid_zip}" }

      before do
        allow(Rails.cache).to receive(:read).with(invalid_cache_key).and_return(nil)

        stub_request(:get, /api.openweathermap.org/)
          .with(query: hash_including(zip: "#{invalid_zip},us"))
          .to_return(status: 404, body: { cod: '404', message: 'city not found' }.to_json)
      end

      it 'raises a WeatherClient::Error' do
        expect {
          WeatherClient.fetch_forecast_by_zip(invalid_zip)
        }.to raise_error(WeatherClient::Error, /API Error: 404 - city not found/)
      end
    end

    context 'when API key is missing' do
      before do
        ENV['OPENWEATHER_API_KEY'] = nil
      end

      it 'raises a WeatherClient::Error' do
        expect {
          WeatherClient.fetch_forecast_by_zip(zip)
        }.to raise_error(WeatherClient::Error, 'Missing API key')
      end
    end

    context 'when API request times out' do
      before do
        allow(Rails.cache).to receive(:read).with(cache_key).and_return(nil)

        stub_request(:get, /api.openweathermap.org/).to_timeout
      end

      it 'raises a WeatherClient::Error' do
        expect {
          WeatherClient.fetch_forecast_by_zip(zip)
        }.to raise_error(WeatherClient::Error, /execution expired/)
      end
    end
  end
end
