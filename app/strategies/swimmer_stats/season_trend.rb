# frozen_string_literal: true

# = SwimmerStats module
#
# Container for swimmer-centric statistics.
#
module SwimmerStats
  #
  # = SeasonTrend strategy object
  #
  # Compares the individual results of a swimmer in a reference championship year
  # against the 3 championship years before it, for each event type and pool type.
  #
  # Championship years follow the same rule used by the Goggle Cup
  # (see GogglesDb::Season::CHAMPIONSHIP_YEAR_SQL): all seasons of any federation
  # sharing the same championship year are pooled together.
  #
  # All timings and timing differences are expressed in hundredths of a second;
  # a negative difference means "faster".
  #
  # == Usage example:
  # > trend = SwimmerStats::SeasonTrend.new(swimmer: swimmer, base_year: 2026)
  # > trend.years          # => [2026, 2025, 2024, 2023]
  # > trend.current_rows   # => rows for the events swum during the base year
  # > trend.other_rows     # => rows for the events swum only during the previous years
  #
  class SeasonTrend
    # Number of previous championship years compared against the base year
    PREVIOUS_YEARS = 3

    # Only these pool types are considered (timings are never mixed between them)
    POOL_TYPE_IDS = [GogglesDb::PoolType::MT_25_ID, GogglesDb::PoolType::MT_50_ID].freeze

    # Total timing of a result row, in hundredths of a second
    TIMING_SQL = '(meeting_individual_results.minutes * 6000 + meeting_individual_results.seconds * 100 ' \
                 '+ meeting_individual_results.hundredths)'

    # Keys of each result row, in the same order of the columns read by the DB fetch
    ROW_KEYS = %i[event_type_id pool_type_id year date hundredths points].freeze

    # Stats of a single championship year for a specific event & pool type
    # (+swims+ is the number of valid results)
    SeasonStat = Struct.new(:swims, :best, :worst, :avg, :avg_points, keyword_init: true)

    # Timing difference, both absolute (hundredths) and relative (percentage of the older timing)
    Delta = Struct.new(:hundredths, :percent, keyword_init: true)

    # Trend row for a specific event & pool type.
    #
    # - <tt>seasons</tt>: Hash of SeasonStat keyed by championship year (only the years with results);
    # - <tt>vs_last</tt>: Delta between the best timings of the base year and of the year before;
    # - <tt>avg_vs_last</tt>: same as above, between the average timings;
    # - <tt>gap_3y</tt>: base year best minus the fastest best of the previous years;
    # - <tt>in_season</tt>: latest minus first swimming day of the base year (best timing of each day).
    #
    # Any of the derived values is +nil+ whenever it can't be computed.
    Row = Struct.new(:event_type, :pool_type, :seasons, :vs_last, :avg_vs_last, :gap_3y, :in_season,
                     keyword_init: true) do
      # Latest championship year having results
      def latest_year
        seasons.keys.max
      end
    end

    attr_reader :swimmer, :base_year

    # Creates a new strategy.
    #
    # == Params:
    # - <tt>:swimmer</tt> => target GogglesDb::Swimmer instance
    # - <tt>:base_year</tt> => reference championship year
    # - <tt>:rows</tt> => (optional) pre-fetched result rows, each one an Hash with the keys
    #   <tt>:event_type_id, :pool_type_id, :year, :date, :hundredths, :points</tt>;
    #   when +nil+, the rows are read from the database.
    #
    def initialize(swimmer:, base_year:, rows: nil)
      @swimmer = swimmer
      @base_year = base_year.to_i
      @source_rows = rows
    end

    # Championship years involved, newest first
    def years
      @years ||= Array.new(PREVIOUS_YEARS + 1) { |idx| base_year - idx }
    end

    # Rows for the events swum during the base year
    def current_rows
      @current_rows ||= all_rows.select { |row| row.seasons.key?(base_year) }
    end

    # Rows for the events swum only during the previous years
    def other_rows
      @other_rows ||= all_rows.reject { |row| row.seasons.key?(base_year) }
    end

    # +true+ when no valid result was found in any of the years
    delegate :empty?, to: :all_rows
    #-- -----------------------------------------------------------------------
    #++

    private

    # All the result rows involved, filtered by the championship years
    def swims
      @swims ||= (@source_rows || fetch_rows).select { |swim| years.include?(swim[:year]) }
    end

    # Reads all valid individual results of the swimmer for the championship years involved
    # (the inner join on the event types leaves out any result of an event without a type)
    def fetch_rows
      GogglesDb::MeetingIndividualResult
        .unscoped
        .joins(meeting_program: { meeting_event: [:event_type, { meeting_session: { meeting: :season } }] })
        .where(swimmer_id: swimmer.id, disqualified: false, meeting_programs: { pool_type_id: POOL_TYPE_IDS })
        .where("#{TIMING_SQL} > 0")
        .where("#{GogglesDb::Season::CHAMPIONSHIP_YEAR_SQL} IN (?)", years)
        .pluck(
          Arel.sql('meeting_events.event_type_id'), Arel.sql('meeting_programs.pool_type_id'),
          GogglesDb::Season::CHAMPIONSHIP_YEAR_SQL, Arel.sql('meetings.header_date'),
          Arel.sql(TIMING_SQL), Arel.sql('meeting_individual_results.standard_points')
        ).map do |values|
          swim = ROW_KEYS.zip(values).to_h
          swim.merge(year: swim[:year].to_i, hundredths: swim[:hundredths].to_i)
        end
    end

    # All trend rows, ordered by event style order and pool type
    def all_rows
      @all_rows ||= swims.group_by { |swim| [swim[:event_type_id], swim[:pool_type_id]] }
                         .map { |(event_type_id, pool_type_id), list| build_row(event_type_id, pool_type_id, list) }
                         .sort_by { |row| [row.event_type.style_order, row.pool_type.id] }
    end

    def event_types
      @event_types ||= GogglesDb::EventType.where(id: swims.pluck(:event_type_id).uniq).index_by(&:id)
    end

    def pool_types
      @pool_types ||= GogglesDb::PoolType.where(id: POOL_TYPE_IDS).index_by(&:id)
    end

    def build_row(event_type_id, pool_type_id, list)
      seasons = list.group_by { |swim| swim[:year] }.transform_values { |year_list| season_stat(year_list) }

      Row.new(event_type: event_types[event_type_id], pool_type: pool_types[pool_type_id], seasons:,
              **derived_values(seasons, list))
    end

    # Values comparing the base year against the previous ones (see Row)
    def derived_values(seasons, list)
      current = seasons[base_year]
      previous = seasons[base_year - 1]

      {
        vs_last: delta(current&.best, previous&.best),
        avg_vs_last: delta(current&.avg, previous&.avg),
        gap_3y: gap_to_older_best(current, seasons.except(base_year).values),
        in_season: in_season_progress(list.select { |swim| swim[:year] == base_year })
      }
    end

    # Base year best minus the fastest best of the older years; +nil+ when either is missing.
    def gap_to_older_best(current, older_stats)
      return nil if current.nil? || older_stats.empty?

      current.best - older_stats.map(&:best).min
    end

    def season_stat(list)
      timings = list.pluck(:hundredths)
      points = list.filter_map { |swim| swim[:points].to_f if swim[:points].to_f.positive? }

      SeasonStat.new(
        swims: timings.size, best: timings.min, worst: timings.max,
        avg: (timings.sum.to_f / timings.size).round,
        avg_points: ((points.sum / points.size).round(2) if points.any?)
      )
    end

    def delta(current, previous)
      return nil unless current && previous

      diff = current - previous
      Delta.new(hundredths: diff, percent: (diff * 100.0 / previous).round(2))
    end

    # Best timing of the latest swimming day minus the best timing of the first one;
    # +nil+ unless the swims span at least 2 different days (swims without a date are ignored).
    def in_season_progress(list)
      days = list.select { |swim| swim[:date] }.group_by { |swim| swim[:date] }
      return nil if days.size < 2

      first_day, last_day = days.keys.minmax
      days[last_day].pluck(:hundredths).min - days[first_day].pluck(:hundredths).min
    end
  end
end
