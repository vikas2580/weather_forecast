Rails.application.routes.draw do
   namespace :api do
    namespace :v1 do
      resource :forecast, only: [:create]
    end
  end
end
