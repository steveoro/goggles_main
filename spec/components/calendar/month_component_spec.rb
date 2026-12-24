# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Calendar::MonthComponent, type: :component do
  include Rails.application.routes.url_helpers

  let(:current_user) { GogglesDb::User.first }

  context 'with a month having some meetings,' do
    subject(:parsed_node) do
      render_inline(described_class.new(calendar_month:, current_user:, managed_teams:, starred_meeting_ids: [upcoming_meeting.id]))
    end

    include_context('calendar month with a meeting for each status')

    let(:managed_teams) { [] }

    # Returns the dates of the cells having a chip for the specified meeting
    def chip_dates_for(meeting)
      parsed_node.css(".cal-day .cal-chip[data-meeting-id='#{meeting.id}']").map { |chip| chip.ancestors('.cal-day').first['data-date'] }
    end

    it 'is bound to its Stimulus controller, with the heading for the whole month' do
      node = parsed_node.at_css('#calendar-month')
      expect(node['data-controller']).to eq('calendar-month')
      expect(node['data-calendar-month-heading-value']).to eq('Tutto il mese · 5 gare')
    end

    it 'renders the navigation with the localized title and the links to the months nearby' do
      expect(parsed_node.at_css('#calendar-month-nav #month-title').text.strip).to eq('Dicembre 2026')
      expect(parsed_node.at_css('#calendar-month-nav a#month-prev')['href']).to eq(calendars_current_path(month: '2026-11'))
      expect(parsed_node.at_css('#calendar-month-nav a#month-next')['href']).to eq(calendars_current_path(month: '2027-01'))
      expect(parsed_node.at_css('#calendar-month-nav a#month-today')['href']).to eq(calendars_current_path(month: '2026-12'))
      expect(parsed_node.at_css('#calendar-month-nav a.disabled')).to be_nil
    end

    it 'renders the header with the names of the days, starting from Monday' do
      expect(parsed_node.css('.cal-grid .cal-weekday').map { |node| node.text.strip }).to eq(%w[lun mar mer gio ven sab dom])
    end

    it 'renders a cell for each day, muting the ones outside the month' do
      expect(parsed_node.css('.cal-grid .cal-day').pluck('data-date')).to eq((Date.new(2026, 11, 30)..Date.new(2027, 1, 3)).map(&:iso8601))
      expect(parsed_node.css('.cal-day--out').pluck('data-date')).to eq(%w[2026-11-30 2027-01-01 2027-01-02 2027-01-03])
      expect(parsed_node.css('.cal-day--today').pluck('data-date')).to eq(['2026-12-13'])
    end

    it 'renders a chip for each meeting on each one of its days' do
      expect(chip_dates_for(multi_day_meeting)).to eq(%w[2026-12-12 2026-12-13])
      expect(chip_dates_for(no_sessions_meeting)).to eq(%w[2026-12-13])
      expect(chip_dates_for(upcoming_meeting)).to eq(%w[2026-12-20])
      expect(chip_dates_for(past_meeting)).to eq(%w[2026-12-06])
      expect(chip_dates_for(cancelled_meeting)).to eq(%w[2026-12-27])
    end

    it 'renders the mark on the chips of the starred meetings only' do
      expect(parsed_node.css('.cal-star-mark:has(i)').pluck('class')).to eq(["cal-star-mark cal-star-mark-#{upcoming_meeting.id}"])
    end

    it 'renders a single card for each meeting, sorted by date' do
      expect(parsed_node.css('#month-meetings .cal-card').pluck('id')).to eq(all_meetings.map { |meeting| "cal-card-#{meeting.id}" })
    end

    it 'does not render any duplicated DOM ID' do
      dom_ids = parsed_node.css('[id]').pluck('id')
      expect(dom_ids).to eq(dom_ids.uniq)
    end

    it 'shows the whole month, without the controls needed only when a day is selected' do
      expect(parsed_node.at_css('#month-list-heading').text.strip).to eq('Tutto il mese · 5 gare')
      expect(parsed_node.at_css('button#month-show-all.d-none').text.strip).to eq('Tutto il mese')
      expect(parsed_node.at_css('#month-no-meetings.d-none').text.strip).to eq('Nessuna gara in questo giorno')
      expect(parsed_node.at_css('.cal-day--selected, .cal-card.d-none')).to be_nil
    end

    it 'renders the team star modal just once, but no team stars without managed teams' do
      expect(parsed_node.css('#team-star-modal').size).to eq(1)
      expect(parsed_node.css('.user-star').size).to eq(5)
      expect(parsed_node.at_css('.team-star')).to be_nil
    end

    context 'when the user manages some teams,' do
      let(:managed_teams) { GogglesDb::Team.first(2) }

      it 'renders also a team star for each meeting' do
        expect(parsed_node.css('.team-star').pluck('id')).to eq(all_meetings.map { |meeting| "team-star-#{meeting.id}" })
        expect(parsed_node.css('#team-star-modal select option').size).to eq(2)
      end
    end

    it 'adds any given content to the navigation toolbar' do
      node = render_inline(described_class.new(calendar_month:, current_user:)) { 'toolbar content' }
      expect(node.at_css('#calendar-month-nav .cal-toolbar').text).to include('toolbar content')
    end
  end

  context 'with a month without meetings,' do
    subject(:parsed_node) do
      season = FactoryBot.create(:season)
      calendar_month = CalendarMonth.new(season_ids: [season.id], today: Date.new(2026, 12, 13))
      render_inline(described_class.new(calendar_month:, current_user:))
    end

    it 'renders both the previous & next links as disabled' do
      %w[month-prev month-next].each do |dom_id|
        link = parsed_node.at_css("a##{dom_id}.disabled")
        expect(link['href']).to be_nil
        expect(link['aria-disabled']).to eq('true')
      end
    end

    it 'shows the message instead of the cards' do
      expect(parsed_node.at_css('#month-list-heading').text.strip).to eq('Tutto il mese · 0 gare')
      expect(parsed_node.at_css('#month-no-meetings').text.strip).to eq('Nessuna gara in questo mese')
      expect(parsed_node.at_css('#month-no-meetings')['class'].split).not_to include('d-none')
      expect(parsed_node.at_css('.cal-card, .cal-chip')).to be_nil
    end
  end

  context 'with an invalid month,' do
    subject { render_inline(described_class.new(calendar_month: nil, current_user:)).to_html }

    it_behaves_like('any subject that renders nothing')
  end

  context 'with an invalid user,' do
    subject { render_inline(described_class.new(calendar_month: CalendarMonth.new(season_ids: []), current_user: nil)).to_html }

    it_behaves_like('any subject that renders nothing')
  end
end
