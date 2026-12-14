Rails.application.routes.draw do
  namespace :api, defaults: { format: :json } do
    namespace :v1 do
      resources :libraries, only: [] do
        resources :books, only: %i[index create] do
          resources :copies, only: [:destroy], controller: 'book_copies'
        end
      end

      match '*unmatched', to: 'errors#not_found', via: :all
    end
  end
end
