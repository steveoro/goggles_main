# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SwimmerStats::SeasonTrend do
  let(:base_year) { 2017 }
  let(:event_type) { GogglesDb::EventType.find_by(code: '100SL') }
  let(:other_event_type) { GogglesDb::EventType.find_by(code: '50FA') }
  let(:pool25) { GogglesDb::PoolType::MT_25_ID }
  let(:pool50) { GogglesDb::PoolType::MT_50_ID }
  let(:swimmer) { GogglesDb::Swimmer.first }

  # Builds a result row with the same keys returned by the DB fetch
  def swim(year, date, hundredths, **options)
    { event_type_id: (options[:event] || event_type).id, pool_type_id: options[:pool] || pool25,
      year:, date: (Date.parse(date) if date), hundredths:, points: options[:points] }
  end

  def trend_for(rows)
    described_class.new(swimmer:, base_year:, rows:)
  end

  describe '#years' do
    it 'lists the base year and the three before it, newest first' do
      expect(trend_for([]).years).to eq([2017, 2016, 2015, 2014])
    end
  end

  context 'without any result,' do
    subject(:trend) { trend_for([]) }

    it 'is empty' do
      expect(trend).to be_empty
    end

    it 'has no current rows' do
      expect(trend.current_rows).to eq([])
    end

    it 'has no other rows' do
      expect(trend.other_rows).to eq([])
    end
  end

  context 'with a single swim in the base year only,' do
    subject(:row) { trend_for([swim(2017, '2017-11-05', 6128, points: 712.5)]).current_rows.first }

    it 'reports the same value as best, worst and average' do
      stat = row.seasons[2017]
      expect([stat.swims, stat.best, stat.worst, stat.avg]).to eq([1, 6128, 6128, 6128])
    end

    it 'reports the average points' do
      expect(row.seasons[2017].avg_points).to eq(712.5)
    end

    it 'has no stats for the years without results' do
      expect(row.seasons.keys).to eq([2017])
    end

    it 'has no change versus the previous season' do
      expect(row.vs_last).to be_nil
    end

    it 'has no gap to the 3-year best' do
      expect(row.gap_3y).to be_nil
    end

    it 'has no in-season progress' do
      expect(row.in_season).to be_nil
    end

    it 'carries the event and pool types' do
      expect([row.event_type, row.pool_type]).to eq([event_type, GogglesDb::PoolType.mt_25])
    end
  end

  context 'with several swims over the four years,' do
    subject(:row) { trend_for(rows).current_rows.first }

    let(:rows) do
      [
        swim(2017, '2017-11-05', 6150, points: 700.0),
        swim(2017, '2018-02-10', 6100),
        swim(2017, '2018-05-20', 6120, points: 720.0),
        swim(2016, '2017-01-15', 6200, points: 690.0),
        swim(2016, '2017-03-12', 6300),
        swim(2015, '2016-02-07', 6050),
        swim(2014, '2015-04-19', 6400)
      ]
    end

    it 'computes count, best, worst and rounded average for the base year' do
      stat = row.seasons[2017]
      expect([stat.swims, stat.best, stat.worst, stat.avg]).to eq([3, 6100, 6150, 6123])
    end

    it 'averages the points only over the results that have them' do
      expect(row.seasons[2017].avg_points).to eq(710.0)
    end

    it 'leaves the average points nil when no result has them' do
      expect(row.seasons[2015].avg_points).to be_nil
    end

    it 'computes the best-time change versus the previous season (negative is faster)' do
      expect([row.vs_last.hundredths, row.vs_last.percent]).to eq([-100, -1.61])
    end

    it 'computes the average-time change versus the previous season' do
      expect([row.avg_vs_last.hundredths, row.avg_vs_last.percent]).to eq([-127, -2.03])
    end

    it 'computes the gap between the base year best and the fastest of the previous three years' do
      expect(row.gap_3y).to eq(50)
    end

    it 'computes the in-season progress as latest minus first swim of the base year' do
      expect(row.in_season).to eq(-30)
    end

    it 'ignores results outside the four years' do
      extra = rows + [swim(2013, '2014-01-12', 5000)]
      expect(trend_for(extra).current_rows.first.seasons.keys).to contain_exactly(2017, 2016, 2015, 2014)
    end
  end

  context 'when the previous season is missing but older ones exist,' do
    subject(:row) do
      trend_for([swim(2017, '2017-11-05', 6150), swim(2015, '2016-02-07', 6050)]).current_rows.first
    end

    it 'has no change versus the previous season' do
      expect(row.vs_last).to be_nil
    end

    it 'still computes the gap to the 3-year best' do
      expect(row.gap_3y).to eq(100)
    end
  end

  context 'when all the base year swims are on the same day,' do
    subject(:row) do
      trend_for([swim(2017, '2017-11-05', 6150), swim(2017, '2017-11-05', 6100)]).current_rows.first
    end

    it 'has no in-season progress' do
      expect(row.in_season).to be_nil
    end
  end

  context 'when a day holds more than one swim,' do
    subject(:row) do
      trend_for([swim(2017, '2017-11-05', 6150), swim(2017, '2017-11-05', 6180),
                 swim(2017, '2018-02-10', 6140), swim(2017, '2018-02-10', 6090)]).current_rows.first
    end

    it 'compares the best swims of the first and latest days' do
      expect(row.in_season).to eq(-60)
    end
  end

  context 'when a swim has no meeting date,' do
    subject(:row) do
      trend_for([swim(2017, '2017-11-05', 6150), swim(2017, nil, 6000), swim(2017, '2018-02-10', 6100)]).current_rows.first
    end

    it 'still counts it in the season stats' do
      expect([row.seasons[2017].swims, row.seasons[2017].best]).to eq([3, 6000])
    end

    it 'leaves it out of the in-season progress' do
      expect(row.in_season).to eq(-50)
    end
  end

  context 'with an event not swum in the base year,' do
    subject(:trend) do
      trend_for([swim(2017, '2017-11-05', 6150),
                 swim(2016, '2017-01-15', 3300, event: other_event_type),
                 swim(2015, '2016-01-17', 3250, event: other_event_type)])
    end

    it 'keeps it out of the current rows' do
      expect(trend.current_rows.map(&:event_type)).to eq([event_type])
    end

    it 'lists it among the other rows' do
      expect(trend.other_rows.map(&:event_type)).to eq([other_event_type])
    end

    it 'reports its latest season swum' do
      expect(trend.other_rows.first.latest_year).to eq(2016)
    end

    it 'is not empty' do
      expect(trend).not_to be_empty
    end
  end

  context 'with the same event in both pool types,' do
    subject(:rows) do
      trend_for([swim(2017, '2017-11-05', 6200, pool: pool50), swim(2017, '2017-11-12', 6150)]).current_rows
    end

    it 'keeps one row for each pool type, 25 m first' do
      expect(rows.map { |row| row.pool_type.id }).to eq([pool25, pool50])
    end

    it 'does not mix the timings' do
      expect(rows.map { |row| row.seasons[2017].best }).to eq([6150, 6200])
    end
  end

  context 'with several events,' do
    subject(:rows) do
      trend_for([swim(2017, '2017-11-05', 6150), swim(2017, '2017-11-05', 3300, event: other_event_type)]).current_rows
    end

    it 'orders the rows by the style order of the event types' do
      expected = [event_type, other_event_type].sort_by(&:style_order)
      expect(rows.map(&:event_type)).to eq(expected)
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  describe 'fetching from the database' do
    # Independent look-up of a fixture swimmer with valid results in the base year:
    let(:valid_results) { valid_results_for(base_year) }
    let(:db_swimmer) do
      GogglesDb::Swimmer.find(
        valid_results.group(:swimmer_id).having('COUNT(*) > 3').limit(50).pluck(:swimmer_id).sample
      )
    end
    let(:trend) { described_class.new(swimmer: db_swimmer, base_year:) }

    def valid_results_for(year)
      GogglesDb::MeetingIndividualResult
        .unscoped
        .joins(meeting_program: { meeting_event: { meeting_session: :meeting } })
        .where(disqualified: false, meeting_programs: { pool_type_id: [pool25, pool50] },
               meetings: { season_id: GogglesDb::Season.unscoped.for_championship_year(year).select(:id) })
        .where('(meeting_individual_results.minutes * 6000 + meeting_individual_results.seconds * 100 ' \
               '+ meeting_individual_results.hundredths) > 0')
    end

    it 'finds as many base year swims as the valid results of the swimmer' do
      expected = valid_results.where(swimmer_id: db_swimmer.id).count
      expect(trend.current_rows.sum { |row| row.seasons[base_year].swims }).to eq(expected)
    end

    it 'finds the same base year best timing for each event and pool type' do
      expected = valid_results.where(swimmer_id: db_swimmer.id)
                              .group('meeting_events.event_type_id', 'meeting_programs.pool_type_id')
                              .minimum('meeting_individual_results.minutes * 6000 + ' \
                                       'meeting_individual_results.seconds * 100 + ' \
                                       'meeting_individual_results.hundredths')
      actual = trend.current_rows.to_h { |row| [[row.event_type.id, row.pool_type.id], row.seasons[base_year].best] }
      expect(actual).to eq(expected.transform_values(&:to_i))
    end

    it 'keeps every row inside the four years' do
      years = (trend.current_rows + trend.other_rows).flat_map { |row| row.seasons.keys }.uniq
      expect(years - trend.years).to be_empty
    end

    it 'finds the same number of swims in the previous championship year' do
      expected = valid_results_for(base_year - 1).where(swimmer_id: db_swimmer.id).count
      actual = (trend.current_rows + trend.other_rows).sum { |row| row.seasons[base_year - 1]&.swims.to_i }
      expect(actual).to eq(expected)
    end

    it 'is empty for a swimmer without results' do
      swimmer_without_results = FactoryBot.create(:swimmer)
      expect(described_class.new(swimmer: swimmer_without_results, base_year:)).to be_empty
    end

    context 'with results that must not be counted,' do
      subject(:trend) { described_class.new(swimmer: badge.swimmer, base_year:) }

      let(:badge) { FactoryBot.create(:badge) }

      # Creates a result for the fixture swimmer in a brand new meeting of the specified championship year
      def create_result(year, pool_type_id: pool25, **attributes)
        program = FactoryBot.create(:meeting_program_individual, pool_type_id:,
                                                                 gender_type_id: badge.swimmer.gender_type_id)
        season_id = GogglesDb::Season.unscoped.for_championship_year(year).pick(:id)
        program.meeting_event.meeting_session.meeting.update_columns(season_id:) # rubocop:disable Rails/SkipsModelValidations
        FactoryBot.create(:meeting_individual_result, badge:, meeting_program: program, disqualified: false,
                                                      minutes: 1, seconds: 0, hundredths: 0, **attributes)
      end

      before do
        create_result(base_year)                              # the only valid one for the base year
        create_result(base_year - 1)                          # the only valid one for the previous year
        create_result(base_year, disqualified: true)
        create_result(base_year, minutes: 0, seconds: 0, hundredths: 0)
        create_result(base_year, pool_type_id: 3)             # 33 m pool
        create_result(base_year - 5)                          # outside the four years
        orphan = create_result(base_year)
        orphan.meeting_program.meeting_event.update_columns(event_type_id: nil) # rubocop:disable Rails/SkipsModelValidations
      end

      it 'counts only the valid result of the base year' do
        expect(trend.current_rows.sum { |row| row.seasons[base_year].swims }).to eq(1)
      end

      it 'counts the valid result of the previous year' do
        rows = trend.current_rows + trend.other_rows
        expect(rows.sum { |row| row.seasons[base_year - 1]&.swims.to_i }).to eq(1)
      end

      it 'has no result for any other year' do
        years = (trend.current_rows + trend.other_rows).flat_map { |row| row.seasons.keys }.uniq
        expect(years).to contain_exactly(base_year, base_year - 1)
      end
    end
  end
end
