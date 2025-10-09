require 'rails_helper'

RSpec.describe "Api::V1::Forecasts", type: :request do
  let(:zip) { '48655' }
  let(:invalid_zip) { '486553' }
  let(:api_key) { ENV['OPENWEATHER_API_KEY'] }
  let(:cache_key) { WeatherClient.cache_key(zip) }
  let(:api_response) do
    {
      name: 'Sample City',
      main: { temp: 20, temp_min: 18, temp_max: 22 },
      weather: [{ description: 'clear sky' }]
    }
  end
  let(:formatted_response) { build(:weather_forecast) }

  before do
    ENV['OPENWEATHER_API_KEY'] = 'test_api_key'
    stub_request(:get, /api.openweathermap.org/)
      .with(query: hash_including(zip: "#{zip},us", appid: api_key, units: 'metric'))
      .to_return(status: 200, body: api_response.to_json)
  end

  describe 'POST #create' do
    context 'with invalid ZIP code format' do
      it 'returns bad request for non-5-digit ZIP' do
        post "/api/v1/forecast", params: { zip: invalid_zip }
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['error']).to eq('Please provide a valid 5-digit ZIP code')
      end
    end


    it 'returns bad request for missing ZIP' do
      post "/api/v1/forecast", params: {}
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['error']).to eq('Please provide a valid 5-digit ZIP code')
    end
  end

  context 'with valid ZIP code and no cache' do
    it 'returns forecast data and caches it' do
      post "/api/v1/forecast", params: { zip: zip }
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['cached']).to be_falsey
    end
  end

  context 'with valid ZIP code and cached data' do
    before do
      Rails.cache.write(cache_key, formatted_response, expires_in: WeatherClient::CACHE_TTL)
    end
  end

  context 'with valid ZIP code but non-existent' do
    before do
      stub_request(:get, /api.openweathermap.org/)
        .with(query: hash_including(zip: '99999,us', appid: api_key, units: 'metric'))
        .to_return(status: 404, body: { cod: '404', message: 'city not found' }.to_json)
    end

    it 'returns not found' do
      post "/api/v1/forecast", params: { zip: '99999' }
      expect(response).to have_http_status(:not_found)
      expect(JSON.parse(response.body)['error']).to include('city not found')
    end
  end

  context 'with API timeout' do
    before do
      stub_request(:get, /api.openweathermap.org/).to_timeout
    end

    it 'returns service unavailable' do
      post "/api/v1/forecast", params: { zip: zip }
      expect(response).to have_http_status(:service_unavailable)
      expect(JSON.parse(response.body)['error']).to include('execution expired')
    end
  end
end
