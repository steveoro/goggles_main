# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CalendarMonth do
  let(:season) { FactoryBot.create(:season, begin_date: Date.new(2026, 9, 1), end_date: Date.new(2027, 8, 31)) }
  let(:today) { Date.new(2026, 11, 10) }

  # Creates a calendar row with its meeting and a session for each one of the specified dates
  def create_calendar(name, dates, header_date: dates.min, cancelled: false, **calendar_options)
    meeting = FactoryBot.create(:meeting, season:, description: name, header_date:, cancelled:)
    dates.each_with_index do |scheduled_date, index|
      FactoryBot.create(:meeting_session, meeting:, scheduled_date:, session_order: index + 1)
    end
    FactoryBot.create(:calendar, meeting:, season:, **calendar_options)
  end

  # Creates a calendar row without a meeting, using the free text dates typical of these rows
  def create_calendar_without_meeting
    FactoryBot.create(:calendar, meeting: nil, season:, meeting_code: 'nomeeting', meeting_name: 'No Meeting',
                                 scheduled_date: '29-30', month: 'Novembre', year: '2026')
  end

  def month_for(month = nil)
    described_class.new(season_ids: [season.id], month:, today:)
  end

  def names_of(entries)
    entries.map { |entry| entry.meeting.description }
  end

  describe '.parse_month' do
    it 'returns the first day of the month for a valid "YYYY-MM" string' do
      expect(described_class.parse_month('2026-11')).to eq(Date.new(2026, 11, 1))
      expect(described_class.parse_month('2027-02')).to eq(Date.new(2027, 2, 1))
    end

    [
      nil, '', 'foo', '2026', '2026-1', '2026-00', '2026-13', '2026-1x', '2026-11-08', ' 2026-11', "2026-11\n", "2026-11\xFF",
      202_611, ['2026-11'], { month: '2026-11' }
    ].each do |value|
      it "returns nil for #{value.inspect}" do
        expect(described_class.parse_month(value)).to be_nil
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  context 'when there are no meetings at all,' do
    subject(:calendar_month) { month_for(Date.new(2027, 1, 1)) }

    before { create_calendar_without_meeting }

    it 'is limited to the current month' do
      expect([calendar_month.first_month, calendar_month.last_month, calendar_month.today_month, calendar_month.month])
        .to all(eq(Date.new(2026, 11, 1)))
      expect(calendar_month.prev_month).to be_nil
      expect(calendar_month.next_month).to be_nil
    end

    it 'has no entries' do
      expect(calendar_month.entries).to eq([])
      expect(calendar_month.weeks.flatten.map(&:entries)).to all(be_empty)
    end
  end

  context 'with meetings from October to January,' do
    before do
      create_calendar('First', [Date.new(2026, 10, 18)])
      create_calendar('Last', [], header_date: Date.new(2027, 1, 31))
    end

    it 'sets the range using both the session dates and the header dates of the meetings without sessions' do
      expect(month_for.first_month).to eq(Date.new(2026, 10, 1))
      expect(month_for.last_month).to eq(Date.new(2027, 1, 1))
    end

    it 'ignores the meetings of any other season' do
      other_season = FactoryBot.create(:season)
      other_month = described_class.new(season_ids: [other_season.id], today:)
      expect(other_month.first_month).to eq(Date.new(2026, 11, 1))
      expect(other_month.last_month).to eq(Date.new(2026, 11, 1))
    end

    it 'shows the requested month, given any of its days' do
      expect(month_for(Date.new(2026, 12, 25)).month).to eq(Date.new(2026, 12, 1))
    end

    it 'shows the current month when none is requested' do
      expect(month_for.month).to eq(Date.new(2026, 11, 1))
    end

    it 'shows the current month when the requested one is out of range' do
      expect(month_for(Date.new(2026, 9, 30)).month).to eq(Date.new(2026, 11, 1))
      expect(month_for(Date.new(2027, 2, 1)).month).to eq(Date.new(2026, 11, 1))
    end

    it 'has both the previous & the next month inside the range' do
      expect(month_for.prev_month).to eq(Date.new(2026, 10, 1))
      expect(month_for.next_month).to eq(Date.new(2026, 12, 1))
    end

    it 'has no previous month at the start of the range' do
      calendar_month = month_for(Date.new(2026, 10, 1))
      expect(calendar_month.prev_month).to be_nil
      expect(calendar_month.next_month).to eq(Date.new(2026, 11, 1))
    end

    it 'has no next month at the end of the range' do
      calendar_month = month_for(Date.new(2027, 1, 1))
      expect(calendar_month.prev_month).to eq(Date.new(2026, 12, 1))
      expect(calendar_month.next_month).to be_nil
    end

    context 'when the current day is before the range,' do
      let(:today) { Date.new(2026, 8, 20) }

      it 'defaults to the first month' do
        expect([month_for.month, month_for.today_month]).to all(eq(Date.new(2026, 10, 1)))
      end
    end

    context 'when the current day is after the range,' do
      let(:today) { Date.new(2027, 6, 20) }

      it 'defaults to the last month' do
        expect([month_for.month, month_for.today_month]).to all(eq(Date.new(2027, 1, 1)))
      end
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  context 'with a meeting having sessions on several days,' do
    subject(:calendar_month) { month_for(Date.new(2026, 11, 1)) }

    let(:in_month) { [Date.new(2026, 11, 7), Date.new(2026, 11, 21)] }
    let(:all_dates) { [Date.new(2026, 10, 31), *in_month, Date.new(2026, 12, 5)] }
    let(:entry) { calendar_month.entries.first }

    # (Unsorted dates, with 2 sessions on the same day)
    before { create_calendar('Multi', [*all_dates.reverse, in_month.first]) }

    it 'has a single entry for the meeting' do
      expect(names_of(calendar_month.entries)).to eq(['Multi'])
    end

    it 'lists the distinct days of the month and all the session dates, sorted' do
      expect(entry.days).to eq(in_month)
      expect(entry.session_dates).to eq(all_dates)
    end

    it 'shows the same entry on each one of its days in the month, once' do
      in_month.each { |date| expect(calendar_month.entries_for(date)).to eq([entry]) }
      expect(calendar_month.weeks.flatten.select { |day| day.entries.any? }.map(&:date)).to eq(in_month)
    end

    it 'has no entries on any day outside the month' do
      expect(calendar_month.entries_for(Date.new(2026, 10, 31))).to eq([])
      expect(calendar_month.entries_for(Date.new(2026, 12, 5))).to eq([])
    end

    it 'shows the meeting also in the other months' do
      expect(month_for(Date.new(2026, 12, 1)).entries.map(&:days)).to eq([[Date.new(2026, 12, 5)]])
    end
  end

  describe '#entries' do
    subject(:entries) { month_for(Date.new(2026, 11, 1)).entries }

    it 'uses the header date for a meeting without sessions' do
      create_calendar('Header only', [], header_date: Date.new(2026, 11, 22))
      expect(entries.map(&:days)).to eq([[Date.new(2026, 11, 22)]])
      expect(entries.map(&:session_dates)).to eq([[Date.new(2026, 11, 22)]])
    end

    it 'ignores the header date for a meeting with sessions' do
      create_calendar('Moved', [Date.new(2026, 11, 29)], header_date: Date.new(2026, 11, 22))
      expect(entries.map(&:days)).to eq([[Date.new(2026, 11, 29)]])
    end

    it 'ignores the calendar rows without a meeting' do
      create_calendar_without_meeting
      calendar = create_calendar('With meeting', [Date.new(2026, 11, 8)])
      expect(entries.map(&:calendar)).to eq([calendar])
      expect(entries.map(&:meeting)).to eq([calendar.meeting])
    end

    it 'is sorted by first day in the month and then by meeting name' do
      create_calendar('Delta', [Date.new(2026, 11, 8)])
      create_calendar('beta', [Date.new(2026, 11, 8)])
      create_calendar('Alfa', [Date.new(2026, 11, 15)])
      create_calendar('Gamma', [Date.new(2026, 10, 31), Date.new(2026, 11, 8)])
      create_calendar('Omega', [Date.new(2026, 11, 1)])
      expect(names_of(entries)).to eq(%w[Omega beta Delta Gamma Alfa])
    end

    context 'with two calendar rows for the same meeting,' do
      let(:dates) { [Date.new(2026, 11, 7), Date.new(2026, 11, 8)] }
      let!(:first_row) { create_calendar('Twice', dates) }
      let!(:second_row) { FactoryBot.create(:calendar, meeting: first_row.meeting, season:) }

      it 'has a single entry for the meeting, using the first row, once on each one of its days' do
        calendar_month = month_for(Date.new(2026, 11, 1))
        expect(calendar_month.entries.map(&:calendar)).to eq([first_row])
        dates.each { |date| expect(calendar_month.entries_for(date)).to eq(calendar_month.entries) }
        expect(calendar_month.weeks.flatten.sum { |day| day.entries.size }).to eq(2)
      end

      it 'uses the row not cancelled when there is one' do
        first_row.update!(cancelled: true)
        expect(entries.map(&:calendar)).to eq([second_row])
        expect(entries.first).not_to be_cancelled
      end

      it 'uses the first row when they are all cancelled' do
        [first_row, second_row].each { |row| row.update!(cancelled: true) }
        expect(entries.map(&:calendar)).to eq([first_row])
      end
    end

    it 'includes the name of the hosting city' do
      create_calendar('Alfa', [], header_date: today, meeting_place: 'PISCINA COMUNALE, VIA MIOLA, 19 - Saronno 21047 (VA)')
      calendar = create_calendar('Beta', [today], meeting_place: 'Somewhere - Else')
      expect(entries.map(&:city_name)).to eq(['Saronno', calendar.meeting.swimming_pools.first.city.name])
    end
  end

  describe 'the status of each entry' do
    subject(:entry) { month_for(Date.new(2026, 11, 1)).entries.first }

    it 'is neither cancelled nor past for a meeting on the current day' do
      create_calendar('Today', [today])
      expect(entry).not_to be_cancelled
      expect(entry).not_to be_past
    end

    it 'is not past until its last meeting day is over' do
      create_calendar('Started', [today - 1.day, today])
      expect(entry).not_to be_past
    end

    it 'is past when all its meeting days are over' do
      create_calendar('Over', [today - 8.days, today - 1.day])
      expect(entry).to be_past
    end

    it 'is cancelled when the meeting is cancelled' do
      create_calendar('Cancelled meeting', [today + 1.day], cancelled: true)
      expect(entry).to be_cancelled
    end

    it 'is cancelled when the calendar row is cancelled' do
      create_calendar('Cancelled calendar', [today + 1.day]).update!(cancelled: true)
      expect(entry).to be_cancelled
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe '#weeks' do
    subject(:weeks) { month_for(Date.new(2026, 11, 1)).weeks }

    before { create_calendar('Any', [Date.new(2026, 11, 8)]) }

    # (November 2026 starts on Sunday and ends on Monday)
    it 'covers the whole month with full weeks starting from Monday' do
      expect(weeks.size).to eq(6)
      expect(weeks.map(&:size)).to all(eq(7))
      expect(weeks.map { |week| week.first.date }).to all(be_monday)
      expect(weeks.flatten.map(&:date)).to eq((Date.new(2026, 10, 26)..Date.new(2026, 12, 6)).to_a)
    end

    it 'flags just the days belonging to the month' do
      expect(weeks.flatten.select(&:in_month?).map(&:date)).to eq((Date.new(2026, 11, 1)..Date.new(2026, 11, 30)).to_a)
    end

    it 'flags just the current day' do
      expect(weeks.flatten.select(&:today?).map(&:date)).to eq([today])
    end

    it 'flags as past all the days before the current one' do
      expect(weeks.flatten.select(&:past?).map(&:date)).to eq((Date.new(2026, 10, 26)...today).to_a)
    end

    it 'includes the entries of each day' do
      expect(names_of(weeks.second.last.entries)).to eq(['Any'])
      expect(weeks.flatten.sum { |day| day.entries.size }).to eq(1)
    end
  end
end
