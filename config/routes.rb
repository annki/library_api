# frozen_string_literal: true

Rails.application.routes.draw do
  namespace :api, defaults: { format: :json } do
    namespace :v1 do
      resources :libraries, only: [] do
        resources :books, only: %i[index show create destroy] do
          post :borrow, to: 'borrowings#create'
          patch :return, to: 'borrowings#return_book'
        end
      end

      match '*unmatched', to: 'errors#not_found', via: :all
    end
  end
end
