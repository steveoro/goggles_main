# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CalendarsController do
  describe 'GET /current' do
    context 'for an unlogged user' do
      it 'redirects to the login path' do
        get(calendars_current_path)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context 'for a valid signed-in current user,' do
      before do
        user = FactoryBot.create(:user)
        sign_in(user)
      end

      it 'is successful' do
        get(calendars_current_path)
        expect(response).to be_successful
      end

      context 'when requesting a specific month,' do
        # (Any one of the latest seasons will do: the first is always included)
        let(:season) { GogglesDb::Season.find(GogglesDb::LastSeasonId.first.id) }
        let(:first_date) { Date.new(2026, 11, 8) }

        before do
          [first_date, first_date + 2.months].each do |header_date|
            FactoryBot.create(:calendar, season:, meeting: FactoryBot.create(:meeting, season:, header_date:))
          end
          allow(CalendarMonth).to receive(:new).and_call_original
        end

        it 'is successful with a valid month' do
          get(calendars_current_path(month: '2026-12'))
          expect(response).to be_successful
          expect(CalendarMonth).to have_received(:new).with(hash_including(month: Date.new(2026, 12, 1)))
        end

        it 'is successful with an out-of-range month' do
          get(calendars_current_path(month: '1901-01'))
          expect(response).to be_successful
          expect(CalendarMonth).to have_received(:new).with(hash_including(month: Date.new(1901, 1, 1)))
        end

        ['foo', '2026-13', ['2026-12']].each do |invalid_month|
          it "is successful with an invalid month (#{invalid_month.inspect}), using the default one" do
            get(calendars_current_path(month: invalid_month))
            expect(response).to be_successful
            expect(CalendarMonth).to have_received(:new).with(hash_including(month: nil))
          end
        end

        it 'is successful when filtering by name, without preparing the month' do
          get(calendars_current_path(month: '2026-12', calendars_grid: { meeting_name: 'trofeo' }))
          expect(response).to be_successful
          expect(CalendarMonth).not_to have_received(:new)
        end

        it 'is successful with a blank name filter, preparing the month' do
          get(calendars_current_path(calendars_grid: { meeting_name: '' }))
          expect(response).to be_successful
          expect(CalendarMonth).to have_received(:new)
        end
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'GET /starred' do
    context 'for an unlogged user' do
      it 'redirects to the login path' do
        get(calendars_starred_path)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context 'for a valid signed-in current user,' do
      before do
        user = FactoryBot.create(:user)
        sign_in(user)
      end

      it 'is successful' do
        get(calendars_starred_path)
        expect(response).to be_successful
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'GET /starred_map' do
    context 'for an unlogged user' do
      it 'redirects to the login path' do
        get(calendars_starred_map_path)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context 'for a valid signed-in current user,' do
      before do
        user = FactoryBot.create(:user)
        sign_in(user)
      end

      it 'is successful' do
        get(calendars_starred_map_path)
        expect(response).to be_successful
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++
end
