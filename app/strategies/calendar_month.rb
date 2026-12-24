# frozen_string_literal: true

# = CalendarMonth strategy object
#
# Collects everything needed to display a single month of the Meeting calendar for
# a list of seasons: the weeks of the month, the meetings held on each day and the
# range of months that can be browsed.
#
# The "meeting days" of a meeting are the distinct dates of its sessions or, when it
# doesn't have any session yet, just its header date.
# The dates stored in the calendar rows themselves are never used, because they are free
# text (as in "29-30" or "Ottobre"). For the same reason, any calendar row without
# a meeting is ignored.
#
# All data is read from the database only when needed and at most once.
#
# == Usage example:
# > calendar_month = CalendarMonth.new(season_ids: [262, 264], month: CalendarMonth.parse_month('2026-11'))
# > calendar_month.month        # => Sun, 01 Nov 2026
# > calendar_month.prev_month   # => Thu, 01 Oct 2026
# > calendar_month.entries      # => [<CalendarMonth::Entry>, ...]
# > calendar_month.weeks        # => [[<CalendarMonth::Day>, ... (x7)], ...]
#
class CalendarMonth
  # Accepted format for the month parameter ("YYYY-MM")
  MONTH_FORMAT = /\A(\d{4})-(\d{2})\z/

  # = CalendarMonth::Entry
  #
  # A meeting held in the displayed month, with its calendar row.
  #
  # - <tt>calendar</tt>: the GogglesDb::Calendar row;
  # - <tt>meeting</tt>: its GogglesDb::Meeting (never +nil+);
  # - <tt>session_dates</tt>: sorted array of all the meeting days, in any month;
  # - <tt>days</tt>: same as above, but only for the displayed month (never empty).
  #
  class Entry
    attr_reader :calendar, :meeting, :session_dates, :days

    def initialize(calendar:, session_dates:, month:, today:)
      @calendar = calendar
      @meeting = calendar.meeting
      @session_dates = session_dates
      @days = session_dates.select { |date| month.all_month.cover?(date) }
      @today = today
    end

    # Name of the city hosting the meeting, or +nil+ when unknown (see MeetingDecorator#city_name)
    def city_name
      @city_name ||= MeetingDecorator.decorate(meeting).city_name(calendar.meeting_place)
    end

    # +true+ if either the calendar row or its meeting have been cancelled
    def cancelled?
      calendar.cancelled || meeting.cancelled
    end

    # +true+ if all the meeting days are in the past (whatever the header date says):
    # a meeting spanning several weeks is over only after its last day.
    def past?
      session_dates.last < @today
    end
  end

  # = CalendarMonth::Day
  #
  # A single cell of the month grid.
  #
  # - <tt>date</tt>: the Date of the cell;
  # - <tt>entries</tt>: array of CalendarMonth::Entry held on this date (always empty outside the month).
  #
  class Day
    attr_reader :date, :entries

    def initialize(date:, entries:, in_month:, today:)
      @date = date
      @entries = entries
      @in_month = in_month
      @today = today
    end

    # +false+ for the leading & trailing days needed to fill up the weeks
    def in_month?
      @in_month
    end

    # +true+ if this is the current day
    def today?
      date == @today
    end

    # +true+ if this day comes before the current one
    def past?
      date < @today
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  # Parses the month from a request parameter.
  #
  # == Returns:
  # The Date of the first day of the month for a valid "YYYY-MM" string; +nil+ for anything else.
  #
  def self.parse_month(string)
    return unless string.is_a?(String) && string.valid_encoding?

    year, month = MONTH_FORMAT.match(string)&.captures&.map(&:to_i)
    Date.new(year, month) if year && Date.valid_date?(year, month, 1)
  end

  # Creates a new strategy.
  #
  # == Params:
  # - <tt>:season_ids</tt> => array of GogglesDb::Season IDs used to filter the calendar rows
  # - <tt>:month</tt> => any Date in the requested month; when +nil+ or outside the browsable
  #   range, the month displayed will be the one returned by #today_month
  # - <tt>:today</tt> => reference Date for the current day
  #
  def initialize(season_ids:, month: nil, today: Time.zone.today)
    @season_ids = season_ids
    @requested_month = month&.beginning_of_month
    @today = today
  end

  # The month displayed, as the Date of its first day.
  def month
    @month ||= @requested_month&.between?(first_month, last_month) ? @requested_month : today_month
  end

  # First browsable month: the earliest one with a meeting day, or the current month when there are no meetings.
  def first_month
    @first_month ||= (all_meeting_days.min || @today).beginning_of_month
  end

  # Last browsable month: the latest one with a meeting day, or the current month when there are no meetings.
  def last_month
    @last_month ||= (all_meeting_days.max || @today).beginning_of_month
  end

  # The current month or the browsable month nearest to it.
  def today_month
    @today_month ||= @today.beginning_of_month.clamp(first_month, last_month)
  end

  # The month before the one displayed; +nil+ when already at the start of the range.
  def prev_month
    month.prev_month if month > first_month
  end

  # The month after the one displayed; +nil+ when already at the end of the range.
  def next_month
    month.next_month if month < last_month
  end
  #-- -------------------------------------------------------------------------
  #++

  # Array of CalendarMonth::Entry, one for each meeting with at least a meeting day in the month,
  # ordered by first day in the month and then by meeting name.
  def entries
    @entries ||= calendar_rows.map { |row| Entry.new(calendar: row, session_dates: meeting_days[row.id], month:, today: @today) }
                              .sort_by { |entry| [entry.days.first, entry.meeting.description.to_s.downcase, entry.calendar.id] }
  end

  # Array of the CalendarMonth::Entry held on the specified date, with the same order as #entries.
  # Returns an empty array for any date outside the month.
  def entries_for(date)
    entries_by_day.fetch(date, [])
  end

  # Array of weeks covering the whole month, each one an array of 7 CalendarMonth::Day starting from Monday.
  def weeks
    @weeks ||= (month.beginning_of_week(:monday)..month.end_of_month.end_of_week(:monday)).map do |date|
      Day.new(date:, entries: entries_for(date), in_month: month.all_month.cover?(date), today: @today)
    end.each_slice(7).to_a
  end
  #-- -------------------------------------------------------------------------
  #++

  private

  # Hash of the entries of the month, keyed by day
  def entries_by_day
    @entries_by_day ||= entries.each_with_object({}) do |entry, result|
      entry.days.each { |date| (result[date] ||= []) << entry }
    end
  end

  # Hash of all the meeting days (sorted array of distinct Dates) of the seasons, keyed by calendar ID.
  #
  # This single lightweight query gives both the browsable range and the calendar rows to be loaded
  # for the month (the default scopes are skipped because they'd join & include several other tables).
  def meeting_days
    @meeting_days ||= GogglesDb::Calendar.unscoped
                                         .left_outer_joins(meeting: :meeting_sessions)
                                         .where(season_id: @season_ids).where.not(meetings: { id: nil })
                                         .pluck('calendars.id', 'meeting_sessions.scheduled_date', 'meetings.header_date')
                                         .group_by(&:first)
                                         .transform_values { |rows| rows.filter_map(&:second).presence || rows.filter_map(&:third) }
                                         .transform_values { |dates| dates.uniq.sort }
  end

  def all_meeting_days
    @all_meeting_days ||= meeting_days.values.flatten
  end

  # Calendar rows of the month, one for each meeting, including the same associations used by CalendarsGrid.
  #
  # Some meetings of the old seasons have more than one row: the first one not cancelled is used or,
  # when they are all cancelled, just the first one.
  def calendar_rows
    ids = meeting_days.select { |_id, dates| dates.any? { |date| month.all_month.cover?(date) } }.keys

    rows = GogglesDb::Calendar.includes(
      meeting: [
        :swimming_pools,
        { meeting_sessions: [:swimming_pool, { meeting_events: :event_type }] }
      ]
    ).where(id: ids)
    rows.group_by(&:meeting_id).values.map { |same_meeting| same_meeting.min_by { |row| [row.cancelled ? 1 : 0, row.id] } }
  end
end
