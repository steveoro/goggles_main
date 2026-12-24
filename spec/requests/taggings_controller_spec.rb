# frozen_string_literal: true

require 'rails_helper'
require 'support/shared_request_examples'

RSpec.describe TaggingsController do
  let(:fixture_meeting_id) { GogglesDb::Meeting.last(100).sample.id }
  let(:fixture_team_id) { GogglesDb::Team.first(100).sample.id }

  # Returns the Turbo Stream node that updates the marks on the calendar page for the current meeting (nil when missing)
  def star_mark_stream
    Nokogiri::HTML.fragment(response.body)
                  .at_css("turbo-stream[action='update'][targets='.cal-star-mark-#{fixture_meeting_id}'] template")
  end

  describe 'POST /by_user' do
    context 'for an unlogged user' do
      it 'redirects to the login path' do
        post(taggings_by_user_path(meeting_id: fixture_meeting_id))
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context 'for a valid signed-in current user,' do
      before do
        user = FactoryBot.create(:user)
        sign_in(user)
      end

      context 'making a plain HTML request,' do
        before { post(taggings_by_user_path(meeting_id: fixture_meeting_id)) }

        it 'redirects to root_path (fallback) without warning' do
          expect(response).to redirect_to(root_path)
          expect(flash[:warning]).to be_nil
        end
      end

      context 'making a Turbo Stream request with valid parameters,' do
        before do
          post(
            taggings_by_user_path(meeting_id: fixture_meeting_id),
            headers: { 'ACCEPT' => Mime[:turbo_stream].to_s }
          )
        end

        it 'is successful' do
          expect(response).to be_successful
        end

        it 'updates both the star button and the marks on the calendar page' do
          expect(response.body).to include(%(<turbo-stream action="replace" target="user-star-#{fixture_meeting_id}">))
          expect(star_mark_stream.at_css('i.fa-star')).to be_present
        end

        it 'clears the marks when toggled again' do
          post(
            taggings_by_user_path(meeting_id: fixture_meeting_id),
            headers: { 'ACCEPT' => Mime[:turbo_stream].to_s }
          )
          expect(star_mark_stream).to be_present
          expect(star_mark_stream.at_css('i.fa-star')).to be_nil
        end
      end

      context 'making a Turbo Stream request with missing or invalid parameters,' do
        before do
          post(
            taggings_by_user_path(meeting_id: 0),
            headers: { 'ACCEPT' => Mime[:turbo_stream].to_s }
          )
        end

        it_behaves_like('invalid row id GET request')
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'POST /by_team' do
    context 'for an unlogged user' do
      it 'redirects to the login path' do
        post(taggings_by_team_path, params: { meeting_id: fixture_meeting_id, team_id: fixture_team_id })
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context 'for a valid signed-in current user,' do
      before do
        user = FactoryBot.create(:user)
        sign_in(user)
      end

      context 'making a plain HTML request,' do
        before { post(taggings_by_team_path, params: { meeting_id: fixture_meeting_id, team_id: fixture_team_id }) }

        it 'redirects to root_path (fallback) without warning' do
          expect(response).to redirect_to(root_path)
          expect(flash[:warning]).to be_nil
        end
      end

      context 'making a Turbo Stream request with valid parameters,' do
        before do
          post(
            taggings_by_team_path,
            params: { meeting_id: fixture_meeting_id, team_id: fixture_team_id },
            headers: { 'ACCEPT' => Mime[:turbo_stream].to_s }
          )
        end

        it 'is successful' do
          expect(response).to be_successful
        end

        it 'updates the star button but not the marks on the calendar page, given the user does not belong to the team' do
          expect(response.body).to include(%(<turbo-stream action="replace" target="team-star-#{fixture_meeting_id}">))
          expect(star_mark_stream).to be_present
          expect(star_mark_stream.at_css('i.fa-star')).to be_nil
        end
      end

      context 'making a Turbo Stream request for a team the user belongs to,' do
        # (Any one of the latest seasons will do, even if it's not the same season of the meeting)
        let(:season) { GogglesDb::Season.find(GogglesDb::LastSeasonId.first.id) }
        let(:fixture_meeting_id) { FactoryBot.create(:meeting).id }
        let(:badge) do
          FactoryBot.create(:badge, category_type: season.category_types.first,
                                    team_affiliation: FactoryBot.create(:team_affiliation, season:))
        end
        let(:fixture_team_id) { badge.team_id }

        before do
          user = FactoryBot.create(:user, :without_swimmer_match)
          user.associate_to_swimmer!(badge.swimmer)
          sign_in(user)
          post_by_team
        end

        def post_by_team
          post(
            taggings_by_team_path,
            params: { meeting_id: fixture_meeting_id, team_id: fixture_team_id },
            headers: { 'ACCEPT' => Mime[:turbo_stream].to_s }
          )
        end

        it 'updates also the marks on the calendar page' do
          expect(response).to be_successful
          expect(star_mark_stream.at_css('i.fa-star')).to be_present
        end

        it 'clears the marks when toggled again' do
          post_by_team
          expect(star_mark_stream).to be_present
          expect(star_mark_stream.at_css('i.fa-star')).to be_nil
        end

        it 'keeps the marks when the meeting is still tagged by the user' do
          post(taggings_by_user_path(meeting_id: fixture_meeting_id), headers: { 'ACCEPT' => Mime[:turbo_stream].to_s })
          post_by_team
          expect(star_mark_stream.at_css('i.fa-star')).to be_present
        end
      end

      context 'making a Turbo Stream request with missing or invalid parameters,' do
        # (no team_id parameter)
        before do
          post(
            taggings_by_team_path,
            params: { meeting_id: fixture_meeting_id },
            headers: { 'ACCEPT' => Mime[:turbo_stream].to_s }
          )
        end

        it_behaves_like('invalid row id GET request')
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++
end
