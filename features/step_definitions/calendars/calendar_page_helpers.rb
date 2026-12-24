# frozen_string_literal: true

# Selectors & helpers shared by the calendar pages: the table list (starred & search results)
# and the month view (current).
module CalendarPageHelpers
  # Any meeting "row" of a calendar page: either a table row or a month view card
  CALENDAR_ROWS_SELECTOR = '#data-grid table.table tbody tr, #data-grid .cal-card'

  # Waits for the meeting rows (or cards) to be shown; on the month view, makes sure none is filtered out
  def find_calendar_rows
    show_whole_month if page.has_css?('#calendar-month', wait: 0)
    find(CALENDAR_ROWS_SELECTOR, match: :first, visible: :visible)
  end

  # Wrappers of the star buttons; +kind+ is either 'user' or 'team'
  def calendar_star_nodes(kind)
    find_calendar_rows
    find_all("#data-grid span.#{kind}-star")
  end

  # Waits for the month view to be rendered & for its Stimulus controller to be connected
  def wait_for_month_view
    find('#calendar-month[data-calendar-month-selected-value]', visible: :visible)
  end

  # Clears the day selection, if any (today is preselected when it has meetings)
  def show_whole_month
    wait_for_month_view
    return unless page.has_css?('#month-show-all', visible: :visible, wait: 0)

    find_by_id('month-show-all').click
    expect(page).to have_no_css('#month-show-all', visible: :visible)
  end

  # Waits for the end of any smooth scrolling started by the page, so that the next click doesn't miss
  def wait_for_scroll_end
    last_position = nil
    wait_for_condition do
      position = page.evaluate_script('window.scrollY')
      stopped = position == last_position
      last_position = position
      stopped
    end
  end

  # ID of the season used to create the fixtures, one of those displayed by the calendar pages
  def calendar_season
    GogglesDb::Season.find(GogglesDb::LastSeasonId.limit(1).pick(:id))
  end

  # Season IDs displayed by the calendar pages (same rule as CalendarsController#filtered_last_season_ids)
  def calendar_season_ids
    ids = GogglesDb::LastSeasonId.all.map(&:id)
    base_group_id = (ids.first / 10) * 10
    ids.select { |id| (id / base_group_id).positive? }
  end

  # Returns at least +count+ calendar rows having a meeting held just once, between the two dates
  # (both included), creating only the missing ones: Cucumber commits its writes to the test DB.
  def ensure_calendar_rows(count, dates)
    rows = GogglesDb::Calendar.for_season(calendar_season).to_a.select { |row| single_day_row_between?(row, dates) }
    (count - rows.size).times { rows << create_calendar_row(rand(dates)) }
    rows
  end

  # Creates a calendar row, with its meeting on the specified date
  def create_calendar_row(date)
    meeting = FactoryBot.create(:meeting, season: calendar_season, header_date: date)
    FactoryBot.create(:calendar, meeting:)
  end

  private

  def single_day_row_between?(row, dates)
    meeting = row.meeting
    return false if meeting.nil? || row.cancelled || meeting.cancelled || meeting.header_date.nil?

    dates.cover?(meeting.header_date) &&
      meeting.meeting_sessions.all? { |session| session.scheduled_date == meeting.header_date }
  end
end

World(CalendarPageHelpers)
