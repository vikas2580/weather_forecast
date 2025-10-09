require 'httparty'

class WeatherClient
  class Error < StandardError; end

  BASE_URL = 'https://api.openweathermap.org/data/2.5/weather'
  CACHE_TTL = 30.minutes

  def self.fetch_forecast_by_zip(zip)
    cache_key = cache_key(zip)
    cached = Rails.cache.read(cache_key)
    return { data: cached, cached: true } if cached

    api_key = ENV['OPENWEATHER_API_KEY']
    raise Error, 'Missing API key' unless api_key.present?

    begin
      response = HTTParty.get(BASE_URL, query: { zip: "#{zip},us", appid: api_key, units: 'metric' })
      body = JSON.parse(response.body)

      if response.code == 404 || body['message']&.match?(/city not found/i)
        raise Error, "API Error: 404 - city not found"
      elsif response.code != 200
        raise Error, "API error (#{response.code})"
      end

      formatted = OpenStruct.new(
        city: body['name'],
        temperature_c: body['main']['temp'],
        temp_min_c: body['main']['temp_min'],
        temp_max_c: body['main']['temp_max'],
        description: body['weather'][0]['description'],
        fetched_at: Time.current.utc.round(3).to_s
      )

      Rails.cache.write(cache_key, formatted, expires_in: CACHE_TTL)
      { data: formatted, cached: false }

    rescue Net::OpenTimeout, Net::ReadTimeout, Errno::ETIMEDOUT, StandardError => e
      raise Error, e.message
    end
  end

  def self.cache_key(zip)
    "weather_forecast_#{zip}"
  end
end
