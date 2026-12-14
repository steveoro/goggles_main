# frozen_string_literal: true

# rubocop:disable-next Metrics/BlockLength
Rails.application.routes.draw do
  devise_for :users, class_name: 'GogglesDb::User',
                     controllers: {
                       omniauth_callbacks: 'users/omniauth_callbacks',
                       registrations: 'users/registrations',
                       sessions: 'users/sessions'
                     }
  get 'up', to: 'rails/health#show', as: :rails_health_check
  root to: 'home#index'

  # Mounting and usage of the Core Engine:
  mount GogglesDb::Engine => '/'
  # Job UI (Mission Control for Solid Queue):
  authenticated :user, ->(user) { GogglesDb::GrantChecker.admin?(user) } do
    mount MissionControl::Jobs::Engine, at: '/jobs'
  end

  post 'api_sessions/jwt', format: :json
  get 'users/google_oauth/continue'

  get 'calendars/current'
  get 'calendars/starred'
  get 'calendars/starred_map'

  get 'home/index'
  get 'home/about'
  get 'home/latest_updates'
  get 'home/contact_us'
  post 'home/contact_us'
  get 'home/reactivate'
  post 'home/reactivate'
  get 'home/dashboard'
  get 'home/too_many_requests'

  get 'chrono', to: 'chrono#index'
  get 'chrono/index'
  get 'chrono/download/:id', to: 'chrono#download', as: 'chrono_download'
  get 'chrono/new'
  post 'chrono/rec'
  post 'chrono/commit'
  delete 'chrono/delete/:id', to: 'chrono#delete', as: 'chrono_delete'

  get 'issues/faq_index' # FAQ-like landing page
  get 'issues/my_reports' # actual report index for the current user
  get 'issues/new_type0'
  get 'issues/new_type1b'
  get 'issues/new_type1b1'
  get 'issues/new_type2b1'
  post 'issues/create_type0'
  post 'issues/create_type1a'
  post 'issues/create_type1b'
  post 'issues/create_type1b1'
  post 'issues/create_type2b1'
  post 'issues/create_type3b'
  post 'issues/create_type3c'
  post 'issues/create_type4'
  delete 'issues/destroy/:id', to: 'issues#destroy', as: 'issues_destroy'

  post 'laps/edit_modal' # XHR only
  resources :laps, only: %i[create update destroy] # XHR only
  post 'relay_laps/edit_modal' # XHR only
  resources :relay_laps, only: %i[create update destroy] # XHR only

  put 'lookup/matching_swimmers'

  get 'maintenance', to: 'maintenance#index'
  get 'search/smart'

  get 'meetings',                 to: 'meetings#index',       as: 'meetings'
  get 'meetings/show/:id',        to: 'meetings#show',        as: 'meeting_show'
  get 'meetings/for_swimmer/:id', to: 'meetings#for_swimmer', as: 'meetings_for_swimmer'
  get 'meetings/for_team/:id',    to: 'meetings#for_team',    as: 'meetings_for_team'
  get 'meetings/team_results/:id',    to: 'meetings#team_results',    as: 'meeting_team_results'
  get 'meetings/swimmer_results/:id', to: 'meetings#swimmer_results', as: 'meeting_swimmer_results'
  get 'meetings/show_event_section/:id', to: 'meetings#show_event_section', as: 'meeting_show_event_section'

  get 'swimming_pools/show/:id', to: 'swimming_pools#show', as: 'swimming_pool_show'

  get 'swimmers/show/:id',          to: 'swimmers#show',          as: 'swimmer_show'
  get 'swimmers/history_recap/:id', to: 'swimmers#history_recap', as: 'swimmer_history_recap'
  get 'swimmers/goggles_cup_base_timings/:id', to: 'swimmers#goggles_cup_base_timings',
                                               as: 'swimmer_goggles_cup_base_timings'
  get 'swimmers/goggles_cup_ranking/:id', to: 'swimmers#goggles_cup_ranking',
                                          as: 'swimmer_goggles_cup_ranking'
  get 'swimmers/season_trend/:id', to: 'swimmers#season_trend', as: 'swimmer_season_trend'
  get 'swimmers/:id/history/:event_type_id', to: 'swimmers#history', as: 'swimmer_history'
  get 'swimmers/:id/event_type_stats/:event_type_id', to: 'swimmers#event_type_stats', as: 'swimmer_event_type_stats'

  post 'taggings/by_user/:meeting_id', to: 'taggings#by_user', as: 'taggings_by_user'
  post 'taggings/by_team', to: 'taggings#by_team', as: 'taggings_by_team' # (No required parameters by design)

  get 'teams/show/:id',             to: 'teams#show',             as: 'team_show'
  get 'teams/current_swimmers/:id', to: 'teams#current_swimmers', as: 'team_current_swimmers'
  get 'teams/records/:id',          to: 'teams#records',          as: 'team_records'

  get 'creative_trainings', to: 'trainings#index', as: 'creative_trainings'

  get 'user_workshops',                 to: 'user_workshops#index',       as: 'user_workshops'
  get 'user_workshops/show/:id',        to: 'user_workshops#show',        as: 'user_workshop_show'
  get 'user_workshops/for_swimmer/:id', to: 'user_workshops#for_swimmer', as: 'user_workshops_for_swimmer'
  get 'user_workshops/for_team/:id',    to: 'user_workshops#for_team',    as: 'user_workshops_for_team'

  get 'goggle_cups',                  to: 'goggle_cups#index', as: 'goggle_cups'
  get 'goggle_cups/smart_selection',  to: 'goggle_cups#smart_selection', as: 'smart_selection_goggle_cups'
  post 'goggle_cups/compute',         to: 'goggle_cups#compute',     as: 'compute_goggle_cups'
  post 'goggle_cups/save',            to: 'goggle_cups#save',        as: 'save_goggle_cups'
  post 'goggle_cups/clear_ranking',   to: 'goggle_cups#clear_ranking', as: 'clear_ranking_goggle_cups'
  post 'goggle_cups/:id/publish',     to: 'goggle_cups#publish',     as: 'publish_goggle_cup'
  post 'goggle_cups/:id/unpublish',   to: 'goggle_cups#unpublish',   as: 'unpublish_goggle_cup'
  get 'goggle_cups/:id/ranking',      to: 'goggle_cups#ranking',     as: 'goggle_cup_ranking'
  get 'goggle_cups/:id/base_timings', to: 'goggle_cups#base_timings', as: 'goggle_cup_base_timings'

  get 'tools/fin_score'
  get 'tools/compute_fin_score', format: :json
  get 'tools/delta_timings'
  get 'tools/compute_deltas'

  # Catch-all redirect in case of 404s (excludes Rails engine routes like
  # ActiveStorage's /rails/active_storage/*, which are appended below)
  get '*path', to: 'application#redirect_missing',
               constraints: ->(req) { !req.path.start_with?('/rails/') }
end
