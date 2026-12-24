# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Calendar::DayCellComponent, type: :component do
  include_context('calendar month with a meeting for each status')

  # Renders the cell for the specified date
  def render_day(date, starred_meeting_ids: [])
    render_inline(described_class.new(day: day_for(date), starred_meeting_ids:))
  end

  context 'with a day having some meetings,' do
    subject(:parsed_node) { render_day(today, starred_meeting_ids: [multi_day_meeting.id]) }

    let(:cell) { parsed_node.at_css('.cal-day') }
    let(:multi_day_chip) { parsed_node.at_css(".cal-chip[data-meeting-id='#{multi_day_meeting.id}']") }
    let(:no_sessions_chip) { parsed_node.at_css(".cal-chip[data-meeting-id='#{no_sessions_meeting.id}']") }

    it 'renders the number & the date of the day, highlighting the current one' do
      expect(cell['class'].split).to contain_exactly('cal-day', 'cal-day--today')
      expect(cell['data-date']).to eq('2026-12-13')
      expect(parsed_node.at_css('.cal-day-num').text.strip).to eq('13')
    end

    it 'can be selected with a click anywhere, without being an interactive element itself' do
      expect(cell['data-action']).to eq('click->calendar-month#selectDay')
      expect(cell['data-calendar-month-target']).to eq('day')
      expect(cell.attributes.keys & %w[role tabindex aria-pressed aria-label]).to be_empty
    end

    it 'renders the day number as a toggle button, not pressed' do
      button = cell.at_css('> button.cal-day-num')
      expect(button['type']).to eq('button')
      expect(button['aria-pressed']).to eq('false')
    end

    it 'includes the localized heading for the filtered list, used also as label of the toggle button' do
      expect(cell['data-heading']).to eq('Domenica 13 dicembre · 2 gare')
      expect(cell.at_css('.cal-day-num')['aria-label']).to eq(cell['data-heading'])
    end

    it 'renders a chip for each meeting, sorted by name' do
      # ("Trofeo Multi" starts on the day before)
      expect(parsed_node.css('button.cal-chip').pluck('data-meeting-id'))
        .to eq([multi_day_meeting.id.to_s, no_sessions_meeting.id.to_s])
      expect(parsed_node.css('button.cal-chip').pluck('type')).to all(eq('button'))
      expect(parsed_node.css('button.cal-chip').pluck('data-date')).to all(eq('2026-12-13'))
      expect(parsed_node.css('button.cal-chip').pluck('data-action')).to all(eq('calendar-month#openMeeting'))
    end

    it 'shows the city & the name of the meeting on each chip' do
      expect(multi_day_chip['title']).to eq(multi_day_meeting.decorate.display_label)
      expect(multi_day_chip.at_css('.cal-chip-city').text.strip).to eq(multi_day_meeting.swimming_pools.first.city.name)
      expect(multi_day_chip.at_css('.cal-chip-name').text.strip).to eq('Trofeo Multi')
      expect(no_sessions_chip.at_css('.cal-chip-city').text.strip).to eq('Saronno')
    end

    it 'renders the star mark just for the starred meetings, with an empty placeholder for all others' do
      expect(multi_day_chip.at_css(".cal-star-mark.cal-star-mark-#{multi_day_meeting.id} i.fa-star")).to be_present
      expect(no_sessions_chip.at_css(".cal-star-mark.cal-star-mark-#{no_sessions_meeting.id}").inner_html.strip).to be_empty
    end

    it 'does not flag the chips as past or cancelled' do
      expect(parsed_node.css('.cal-chip.bg-light-cyan2').size).to eq(2)
      expect(parsed_node.at_css('.cal-chip--past, .cal-chip--cancelled, .bg-light-grey')).to be_nil
    end
  end

  context 'with a day in the past,' do
    it 'flags all the chips as past, even if the meeting has other days to come' do
      chip = render_day(today - 1.day).at_css('.cal-chip')
      expect(chip['data-meeting-id']).to eq(multi_day_meeting.id.to_s)
      expect(chip['class'].split).to contain_exactly('cal-chip', 'bg-light-grey', 'cal-chip--past')
    end
  end

  context 'with a day having a cancelled meeting,' do
    it 'flags the chip as cancelled' do
      chip = render_day(Date.new(2026, 12, 27)).at_css('.cal-chip')
      expect(chip['data-meeting-id']).to eq(cancelled_meeting.id.to_s)
      expect(chip['class'].split).to contain_exactly('cal-chip', 'bg-light-grey', 'cal-chip--cancelled')
    end
  end

  context 'with a meeting without a city,' do
    let(:no_sessions_meeting) { create_calendar_meeting('Trofeo Senza Luogo', [], header_date: today, meeting_place: nil) }

    it 'falls back to the short name of the meeting, just for the phones' do
      city_node = render_day(today).at_css(".cal-chip[data-meeting-id='#{no_sessions_meeting.id}'] .cal-chip-city")
      expect(city_node.text.strip).to eq(no_sessions_meeting.decorate.short_label).and be_present
      expect(city_node['class'].split).to include('d-md-none')
    end
  end

  context 'with a day without meetings,' do
    subject(:parsed_node) { render_day(Date.new(2026, 12, 14)) }

    it 'can be selected but has no chips' do
      expect(parsed_node.at_css('.cal-day')['data-heading']).to eq('Lunedì 14 dicembre · 0 gare')
      expect(parsed_node.at_css('.cal-day')['data-action']).to eq('click->calendar-month#selectDay')
      expect(parsed_node.at_css('.cal-day button.cal-day-num')).to be_present
      expect(parsed_node.at_css('.cal-chip')).to be_nil
    end
  end

  context 'with a day outside the month,' do
    subject(:parsed_node) { render_day(Date.new(2026, 11, 30)) }

    it 'renders an empty cell that cannot be selected' do
      cell = parsed_node.at_css('.cal-day.cal-day--out')
      expect(cell['data-date']).to eq('2026-11-30')
      expect(cell.attributes.keys).to contain_exactly('class', 'data-date')
      expect(cell.text.strip).to be_empty
    end
  end

  context 'with an invalid parameter,' do
    subject { render_inline(described_class.new(day: nil)).to_html }

    it_behaves_like('any subject that renders nothing')
  end
end
