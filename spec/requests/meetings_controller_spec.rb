# frozen_string_literal: true

require 'rails_helper'
require 'support/shared_request_examples'

RSpec.describe MeetingsController do
  describe 'GET /index' do
    context 'with an un-logged user' do
      it 'is a redirect to the login path' do
        get(meetings_path)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context 'with a logged-in user without an associated swimmer,' do
      before do
        user = FactoryBot.create(:user)
        sign_in(user)
      end

      it 'is a redirect to the root path' do
        get(meetings_path)
        expect(response).to redirect_to(root_path)
      end

      it 'sets a flash warning about the missing swimmer association' do
        get(meetings_path)
        expect(flash[:warning]).to eq(I18n.t('home.my.errors.no_associated_swimmer'))
      end
    end

    context 'with a logged-in user associated to a swimmer,' do
      before do
        user = GogglesDb::User.includes(swimmer: [:gender_type])
                              .joins(swimmer: [:gender_type])
                              .first(50)
                              .sample
        expect(user).to be_a(GogglesDb::User).and be_valid
        expect(user.swimmer).to be_a(GogglesDb::Swimmer).and be_valid
        sign_in(user)
      end

      it 'is successful' do
        get(meetings_path)
        expect(response).to be_successful
      end

      context 'when filtering data by :meeting_date,' do
        it 'is successful' do
          get(meetings_path(meetings_grid: { meeting_date: '2019-12-15' }))
          expect(response).to be_successful
        end
      end

      context 'when filtering data by :meeting_name,' do
        it 'is successful' do
          get(meetings_path(meetings_grid: { meeting_name: 'Riccione' }))
          expect(response).to be_successful
        end
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'GET /show/:id' do
    context 'with a valid row id' do
      let(:meeting_id) { GogglesDb::Meeting.first(100).pluck(:id).sample }

      it 'returns http success' do
        get(meeting_show_path(meeting_id))
        expect(response).to have_http_status(:success)
      end

      it 'keeps the event title centered and places the report button at the right row end' do
        meeting_event = GogglesDb::MeetingEvent.joins(:meeting).first
        sign_in(FactoryBot.create(:user))

        get(meeting_show_path(meeting_event.meeting.id))

        document = response.parsed_body
        header = document.at_css("thead#mevent-#{meeting_event.id} .mevent-title-content")
        expect(document.at_css('section#meeting-show-results[data-controller="meeting-anchor"]')).to be_present
        expect(header.at_css('h4.mb-0')).to be_present
        expect(header.at_css('.mevent-report-missing > a.issue-type1b-btn')).to be_present
        expect(header.at_css('h4 a.issue-type1b-btn')).not_to be_present
      end

      it 'excludes result rows whose swimmer no longer exists' do
        source_mir = GogglesDb::MeetingIndividualResult.joins(:meeting, :swimmer).first
        source_mir.swimmer_id = GogglesDb::Swimmer.maximum(:id) + 1
        source_mir.save!(validate: false)

        get(meeting_show_path(source_mir.meeting.id))

        expect(response).to have_http_status(:success)
        expect(response.body).not_to include("id=\"mir#{source_mir.id}\"")
      end

      it 'excludes relay result rows whose team no longer exists' do
        source_mrr = GogglesDb::MeetingRelayResult.joins(:meeting, :team).first
        meeting_id = source_mrr.meeting.id
        source_mrr.team_id = GogglesDb::Team.maximum(:id) + 1
        source_mrr.save!(validate: false)

        get(meeting_show_path(meeting_id))

        expect(response).to have_http_status(:success)
        expect(response.body).not_to include("id=\"mrr#{source_mrr.id}\"")
      end

      it 'excludes relay legs whose swimmer no longer exists' do
        source_mrr = GogglesDb::MeetingRelayResult.joins(:meeting, :team, :meeting_relay_swimmers).first
        source_leg = source_mrr.meeting_relay_swimmers.first
        meeting_id = source_mrr.meeting.id
        source_leg.swimmer_id = GogglesDb::Swimmer.maximum(:id) + 1
        source_leg.save!(validate: false)

        get(meeting_show_path(meeting_id))

        expect(response).to have_http_status(:success)
        expect(response.body).not_to include("id=\"detail-mrs#{source_leg.id}\"")
      end
    end

    context 'with an invalid row id' do
      before { get(meeting_show_path(-1)) }

      it_behaves_like('invalid row id GET request')
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'GET XHR /show_event_section' do
    # (Older meeting events are more likely to have results already defined)
    let(:meeting_event_id) { GogglesDb::MeetingEvent.first(300).pluck(:id).sample }

    context 'making a plain HTML request with valid parameters,' do
      before { get(meeting_show_event_section_path(id: meeting_event_id)) }

      it 'redirects to meetings/show/:id for the related meeting' do
        meeting_id = GogglesDb::MeetingEvent.find(meeting_event_id).meeting.id
        expect(response).to redirect_to(meeting_show_path(meeting_id))
      end
    end

    context 'making a Turbo Stream request with valid parameters,' do
      before do
        get(meeting_show_event_section_path(id: meeting_event_id),
            headers: { 'Accept' => 'text/vnd.turbo-stream.html' })
      end

      it 'is successful' do
        expect(response).to be_successful
      end

      it 'returns a Turbo Stream response' do
        expect(response.media_type).to eq('text/vnd.turbo-stream.html')
      end
    end

    context 'making a Turbo Stream request with missing or invalid parameters,' do
      before do
        get(meeting_show_event_section_path(id: 0),
            headers: { 'Accept' => 'text/vnd.turbo-stream.html' })
      end

      it_behaves_like('invalid row id GET request')
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'GET /for_swimmer/:id' do
    context 'with a valid row id' do
      let(:swimmer_id) { GogglesDb::Swimmer.first(100).pluck(:id).sample }

      it 'returns http success' do
        get(meetings_for_swimmer_path(swimmer_id))
        expect(response).to have_http_status(:success)
      end
    end

    context 'with an invalid row id' do
      before { get(meetings_for_swimmer_path(-1)) }

      it_behaves_like('invalid row id GET request')
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'GET /for_team/:id' do
    context 'with a valid row id' do
      let(:team_id) { GogglesDb::Team.first(100).pluck(:id).sample }

      it 'returns http success' do
        get(meetings_for_swimmer_path(team_id))
        expect(response).to have_http_status(:success)
      end
    end

    context 'with an invalid row id' do
      before { get(meetings_for_team_path(-1)) }

      it_behaves_like('invalid row id GET request')
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'GET /team_results/:id' do
    # Make sure we select a meeting with actual results, at least:
    let(:meeting_id) do
      GogglesDb::Meeting.includes(:meeting_individual_results)
                        .joins(:meeting_individual_results)
                        .first(250).pluck(:id)
                        .sample
    end

    context 'with an invalid row id' do
      before do
        sign_in(FactoryBot.create(:user))
        get(meeting_team_results_path(-1))
      end

      it_behaves_like('invalid row id GET request')
    end

    context 'with an un-logged user' do
      context 'when using a valid row id,' do
        before { get(meeting_team_results_path(meeting_id)) }

        it 'redirects to the login path' do
          expect(response).to redirect_to(new_user_session_path)
        end
      end
    end

    context 'with a logged-in user without an associated swimmer,' do
      before do
        user = FactoryBot.create(:user)
        sign_in(user)
        get(meeting_team_results_path(meeting_id))
      end

      it_behaves_like('invalid row id GET request')
    end

    context 'with a logged-in user linked to a swimmer & team but not present in the results,' do
      let(:fixture_season) { GogglesDb::Meeting.find(meeting_id).season }
      let(:fixture_badge)  { FactoryBot.create(:badge, season: fixture_season) }

      before do
        # Creating the badge from scratch will make sure that we won't have any meeting results
        # for this team & swimmer combo:
        expect(fixture_season).to be_a(GogglesDb::Season).and be_valid
        expect(fixture_badge).to be_a(GogglesDb::Badge).and be_valid
        user = FactoryBot.create(:user)
        user.associate_to_swimmer!(fixture_badge.swimmer)
        sign_in(user)
        get(meeting_team_results_path(meeting_id))
      end

      it 'redirects to the meetings/show page' do
        expect(response).to redirect_to(meeting_show_path(meeting_id))
      end

      it 'sets a flash warning for the invalid request' do
        expect(flash[:warning]).to eq(I18n.t('meetings.no_results_to_show_for_team', team: fixture_badge.team.editable_name))
      end
    end

    context 'with a logged-in user linked to a swimmer & team AND present in the chosen results,' do
      let(:fixture_mir) do
        GogglesDb::MeetingIndividualResult.includes(:meeting, :swimmer, :team)
                                          .joins(:meeting, :swimmer, :team)
                                          .where('meetings.id': meeting_id)
                                          .sample
      end
      let(:fixture_swimmer) { fixture_mir.swimmer }
      let(:fixture_team)    { fixture_mir.team }

      before do
        expect(meeting_id).to be_positive
        expect(fixture_mir).to be_a(GogglesDb::MeetingIndividualResult).and be_valid
        expect(fixture_swimmer).to be_a(GogglesDb::Swimmer).and be_valid
        expect(fixture_team).to be_a(GogglesDb::Team).and be_valid

        user = FactoryBot.create(:user)
        user.associate_to_swimmer!(fixture_swimmer)
        sign_in(user)
        get(meeting_team_results_path(meeting_id), params: { team_id: fixture_mir.team_id })
      end

      it 'returns http success' do
        expect(response).to have_http_status(:success)
      end
    end

    context 'with a team that has many swimmers in the chosen meeting,' do
      # [meeting_id, team_id] of a team with enough swimmers to tell apart a query per swimmer:
      let(:fixture_ids) do
        GogglesDb::MeetingIndividualResult.unscoped
                                          .joins(meeting_program: { meeting_event: :meeting_session })
                                          .group('meeting_sessions.meeting_id', 'meeting_individual_results.team_id')
                                          .having('COUNT(DISTINCT meeting_individual_results.swimmer_id) BETWEEN 20 AND 40')
                                          .limit(20)
                                          .pluck('meeting_sessions.meeting_id', 'meeting_individual_results.team_id')
                                          .sample
      end
      let(:team_mirs) do
        GogglesDb::Meeting.find(fixture_ids.first).meeting_individual_results.for_team(GogglesDb::Team.find(fixture_ids.last))
      end
      let(:swimmers_count) { team_mirs.unscope(:order).distinct.count(:swimmer_id) }
      let(:mir_queries) { [] }
      let(:swimmers_grid) { Nokogiri::HTML.fragment(response.body).at_css('#team-results-swimmers-grid') }

      before do
        expect(fixture_ids).to be_an(Array)
        expect(swimmers_count).to be >= 20

        sign_in(FactoryBot.create(:user))
        subscriber = ActiveSupport::Notifications.subscribe('sql.active_record') do |*, payload|
          mir_queries << payload[:sql] if payload[:sql].match?(/\ASELECT .* FROM `meeting_individual_results`/i) && !payload[:cached]
        end
        get(meeting_team_results_path(fixture_ids.first), params: { team_id: fixture_ids.last })
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end

      it 'returns http success' do
        expect(response).to have_http_status(:success)
      end

      it 'lists every swimmer of the team' do
        expect(swimmers_grid.css('tbody > tr').count).to eq(swimmers_count)
      end

      it 'lists every individual result of the team beside its swimmer' do
        expect(swimmers_grid.css('tbody > tr .row.border-bottom').count).to eq(team_mirs.count)
      end

      it 'does not query the individual results once per swimmer' do
        expect(mir_queries.count).to be < swimmers_count
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'GET /swimmer_results/:id' do
    # Make sure we select a meeting with actual results, at least:
    let(:meeting_id) do
      GogglesDb::Meeting.includes(:meeting_individual_results)
                        .joins(:meeting_individual_results)
                        .first(200).pluck(:id)
                        .sample
    end

    context 'with an invalid row id' do
      before do
        sign_in(FactoryBot.create(:user))
        get(meeting_swimmer_results_path(-1))
      end

      it_behaves_like('invalid row id GET request')
    end

    context 'with an un-logged user' do
      context 'when using a valid row id,' do
        before { get(meeting_swimmer_results_path(meeting_id)) }

        it 'redirects to the login path' do
          expect(response).to redirect_to(new_user_session_path)
        end
      end
    end

    context 'with a logged-in user without an associated swimmer,' do
      before do
        user = FactoryBot.create(:user)
        sign_in(user)
        get(meeting_swimmer_results_path(meeting_id))
      end

      it_behaves_like('invalid row id GET request')
    end

    context 'with a logged-in user linked to a swimmer & team but not present in the results,' do
      let(:fixture_season) { GogglesDb::Meeting.find(meeting_id).season }
      let(:fixture_badge)  { FactoryBot.create(:badge, season: fixture_season) }

      before do
        # Creating the badge from scratch will make sure that we won't have any meeting results
        # for this team & swimmer combo:
        expect(fixture_season).to be_a(GogglesDb::Season).and be_valid
        expect(fixture_badge).to be_a(GogglesDb::Badge).and be_valid
        user = FactoryBot.create(:user)
        user.associate_to_swimmer!(fixture_badge.swimmer)
        sign_in(user)
        get(meeting_swimmer_results_path(meeting_id))
      end

      it 'redirects to the meetings/show page' do
        expect(response).to redirect_to(meeting_show_path(meeting_id))
      end

      it 'sets a flash warning for the invalid request' do
        expect(flash[:warning]).to eq(I18n.t('meetings.no_results_to_show_for_swimmer', swimmer: fixture_badge.swimmer.complete_name))
      end
    end

    context 'with a logged-in user linked to a swimmer & team AND present in the chosen results,' do
      let(:fixture_mir) do
        GogglesDb::MeetingIndividualResult.includes(:meeting, :swimmer, :team)
                                          .joins(:meeting, :swimmer, :team)
                                          .where('meetings.id': meeting_id)
                                          .last(200)
                                          .sample
      end
      let(:fixture_swimmer) { fixture_mir.swimmer }
      let(:fixture_team)    { fixture_mir.team }

      before do
        expect(meeting_id).to be_positive
        expect(fixture_mir).to be_a(GogglesDb::MeetingIndividualResult).and be_valid
        expect(fixture_swimmer).to be_a(GogglesDb::Swimmer).and be_valid
        expect(fixture_team).to be_a(GogglesDb::Team).and be_valid

        user = FactoryBot.create(:user)
        user.associate_to_swimmer!(fixture_swimmer)
        sign_in(user)
        get(meeting_swimmer_results_path(meeting_id), params: { swimmer_id: fixture_mir.swimmer_id })
      end

      it 'returns http success' do
        expect(response).to have_http_status(:success)
      end

      it 'links the event label to the exact meeting program on the meeting page' do
        meeting_program = fixture_mir.meeting_program
        expected_anchor = "mprg-#{meeting_program.id}-#{meeting_program.category_type_id}-#{meeting_program.gender_type_id}"
        expected_path = meeting_show_path(id: meeting_id, anchor: expected_anchor)

        event_links = response.parsed_body.css('#swimmer-results-header a').filter_map { |link| link['href'] }
        expect(event_links).to include(expected_path)
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++
end
