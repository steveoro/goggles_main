# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'calendars/current.html.haml' do
  # == Month mode ==
  context 'when displaying a month,' do
    subject(:parsed_node) { Nokogiri::HTML.fragment(rendered) }

    include_context('calendar month with a meeting for each status')

    let(:current_user) { GogglesDb::User.find([1, 2, 4].sample) }
    let(:managed_teams) { [] }

    before do
      sign_in(current_user)
      allow(view).to receive_messages(user_signed_in?: true, current_user:)
      assign(:managed_teams, managed_teams)
      assign(:grid, CalendarsGrid.new { |scope| scope.where(season_id: season.id).page(1).per(8) })
      assign(:calendar_month, calendar_month)
      assign(:starred_meeting_ids, [upcoming_meeting.id])
      render
    end

    it_behaves_like('calendars/current.html.haml rendered in month mode')

    it 'enables the star buttons only for the meetings still to come' do
      expect(parsed_node.css('.user-star a').pluck('id'))
        .to eq([no_sessions_meeting, upcoming_meeting, cancelled_meeting].map { |meeting| "btn-row-star-#{meeting.id}" })
      expect(parsed_node.css('.user-star i.disabled').pluck('id'))
        .to eq([past_meeting, multi_day_meeting].map { |meeting| "btn-row-star-#{meeting.id}" })
      expect(parsed_node.at_css('.team-star')).to be_nil
    end

    it 'marks the chips of the starred meetings' do
      expect(parsed_node.css('.cal-star-mark i').size).to eq(1)
      expect(parsed_node.at_css(".cal-star-mark-#{upcoming_meeting.id} i.fa-star")).to be_present
    end

    context 'when the current user is also a team manager,' do
      let(:managed_teams) { GogglesDb::Team.first(2) }

      it_behaves_like('calendars/current.html.haml rendered in month mode')

      it 'enables also the team star buttons only for the meetings still to come' do
        expect(parsed_node.css('.team-star a').pluck('id'))
          .to eq([no_sessions_meeting, upcoming_meeting, cancelled_meeting].map { |meeting| "btn-team-star-#{meeting.id}" })
        expect(parsed_node.css('.team-star i.disabled').pluck('id'))
          .to eq([past_meeting, multi_day_meeting].map { |meeting| "btn-team-star-#{meeting.id}" })
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  # == Search mode (without a month) ==
  context 'when the current user does not manage any available team and the season is *old*,' do
    include_context('calendar_grid rendered with only expired but valid meeting data')

    before do
      assign(:managed_teams, [])
      CalendarsGrid.managed_teams = []
      grid = CalendarsGrid.new do |scope|
        scope.where(season_id: fixture_season_id).page(1).per(8)
      end
      assign(:grid, grid)
      render
    end

    it 'includes the section title' do
      expect(parsed_node.at_css('section#current-calendars-title')).to be_present
      expect(parsed_node.at_css('section#current-calendars-title h4').text.strip).to include(I18n.t('calendars.dashboard.title'))
    end

    it 'includes the search results title and the link to go back to the month' do
      expect(parsed_node.at_css('section#calendar-search-title h5').text.strip).to eq(I18n.t('calendars.month.search_results'))
      expect(parsed_node.at_css('section#calendar-search-title a#back-to-month')['href']).to eq(calendars_current_path)
      expect(parsed_node.at_css('#calendar-month')).to be_nil
    end

    it 'includes the datagrid section with the filtering form' do
      expect(parsed_node.at_css('section#data-grid form')).to be_present
    end

    it 'includes the datagrid filtering show button in the top row' do
      expect(parsed_node.at_css('section#data-grid .row#datagrid-top-row #filter-show-btn button')).to be_present
    end

    it_behaves_like('calendars/current.html.haml rendered with only valid but *expired* meeting data')
  end

  context 'when the current user does not manage any available team but the season is NEW,' do
    include_context('calendar_grid rendered with valid & not expired meeting data')

    before do
      assign(:managed_teams, [])
      CalendarsGrid.managed_teams = []
      grid = CalendarsGrid.new do |scope|
        scope.where(season_id: fixture_season_id).page(1).per(8)
      end
      assign(:grid, grid)
      render
    end

    it 'includes the section title' do
      expect(parsed_node.at_css('section#current-calendars-title')).to be_present
      expect(parsed_node.at_css('section#current-calendars-title h4').text.strip).to include(I18n.t('calendars.dashboard.title'))
    end

    it 'includes the datagrid section with the filtering form' do
      expect(parsed_node.at_css('section#data-grid form')).to be_present
    end

    it 'includes the datagrid filtering show button in the top row' do
      expect(parsed_node.at_css('section#data-grid .row#datagrid-top-row #filter-show-btn button')).to be_present
    end

    it_behaves_like('calendars/current.html.haml rendered with still valid (not expired) meeting data')
  end
  #-- -------------------------------------------------------------------------
  #++

  context 'when the current user is also a team manager for the displayed *old* season,' do
    include_context('calendar_grid rendered with only expired but valid meeting data')

    before do
      # Given that we force both the domain and the managed teams with assigns, it doesn't matter
      # if the current user has actually any ManagedAffiation rows for the displayed season rows
      managed_teams = GogglesDb::Team.first(100).sample(2)
      assign(:managed_teams, managed_teams)
      CalendarsGrid.managed_teams = managed_teams
      grid = CalendarsGrid.new do |scope|
        scope.where(season_id: fixture_season_id).page(1).per(8)
      end
      assign(:grid, grid)
      render
    end

    it 'includes the section title' do
      expect(parsed_node.at_css('section#current-calendars-title')).to be_present
      expect(parsed_node.at_css('section#current-calendars-title h4').text.strip).to include(I18n.t('calendars.dashboard.title'))
    end

    it 'includes the datagrid section with the filtering form' do
      expect(parsed_node.at_css('section#data-grid form')).to be_present
    end

    it 'includes the datagrid filtering show button in the top row' do
      expect(parsed_node.at_css('section#data-grid .row#datagrid-top-row #filter-show-btn button')).to be_present
    end

    it 'renders a *disabled* team-star widget for each row in the grid' do
      expect(parsed_node.at_css('section#data-grid table.table tbody tr')).to be_present
      grid_domain.each do |calendar_row|
        # This should always work, even when the meeting_id is not set:
        expect(parsed_node.css("section#data-grid table.table tbody tr td span#team-star-#{calendar_row.meeting_id}")).to be_present
        # The view component though should always be a disabled non-link node:
        expect(parsed_node.css("section#data-grid table.table tbody tr td i#btn-team-star-#{calendar_row.meeting_id}.disabled")).to be_present
      end
    end

    it_behaves_like('calendars/current.html.haml rendered with only valid but *expired* meeting data')
  end

  context 'when the current user is also a team manager for the displayed NEW season,' do
    include_context('calendar_grid rendered with valid & not expired meeting data')

    before do
      # Given that we force both the domain and the managed teams with assigns, it doesn't matter
      # if the current user has actually any ManagedAffiation rows for the displayed season rows
      managed_teams = GogglesDb::Team.first(100).sample(2)
      assign(:managed_teams, managed_teams)
      CalendarsGrid.managed_teams = managed_teams
      grid = CalendarsGrid.new do |scope|
        scope.where(season_id: fixture_season_id).page(1).per(8)
      end
      assign(:grid, grid)
      render
    end

    it 'includes the section title' do
      expect(parsed_node.at_css('section#current-calendars-title')).to be_present
      expect(parsed_node.at_css('section#current-calendars-title h4').text.strip).to include(I18n.t('calendars.dashboard.title'))
    end

    it 'includes the datagrid section with the filtering form' do
      expect(parsed_node.at_css('section#data-grid form')).to be_present
    end

    it 'includes the datagrid filtering show button in the top row' do
      expect(parsed_node.at_css('section#data-grid .row#datagrid-top-row #filter-show-btn button')).to be_present
    end

    it 'renders an enabled team-star widget for each row in the grid' do
      expect(parsed_node.at_css('section#data-grid table.table tbody tr')).to be_present
      grid_domain.each do |calendar_row|
        # This should always work, even when the meeting_id is not set:
        expect(parsed_node.css("section#data-grid table.table tbody tr td span#team-star-#{calendar_row.meeting_id}")).to be_present
        # The view component should always be an enabled link:
        expect(parsed_node.css("section#data-grid table.table tbody tr td a#btn-team-star-#{calendar_row.meeting_id}")).to be_present
      end
    end

    it_behaves_like('calendars/current.html.haml rendered with still valid (not expired) meeting data')
  end
  #-- -------------------------------------------------------------------------
  #++
end
