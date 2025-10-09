require 'ostruct'
 
FactoryBot.define do
  factory :weather_forecast, class: OpenStruct do
    city { 'Sample City' }
    temperature_c { 20.0 }
    temp_min_c { 18.0 }
    temp_max_c { 22.0 }
    description { 'clear sky' }
    fetched_at { Time.current.utc }

    initialize_with { new(attributes) }
  end
end
