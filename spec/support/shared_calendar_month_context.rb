# frozen_string_literal: true

# Sets up a displayed month (December 2026) with a meeting for each supported status.
# The current day is fixed to "today", so that nothing depends on the actual date.
#
# DEFINES:
# - today.................: Sunday, December 13th 2026 (the current time is changed accordingly)
# - calendar_month........: the CalendarMonth instance
# - multi_day_meeting.....: 3 days, one of which outside the month & another in the past; has events
# - no_sessions_meeting...: on the current day, header date only
# - upcoming_meeting......: 1 session, but no events
# - past_meeting..........: already over
# - cancelled_meeting.....: cancelled, but still to come; has events
#
RSpec.shared_context('calendar month with a meeting for each status') do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2026, 12, 13) }
  let(:season) { FactoryBot.create(:season, begin_date: Date.new(2026, 9, 1), end_date: Date.new(2027, 8, 31)) }
  let(:calendar_month) { CalendarMonth.new(season_ids: [season.id], month: today, today:) }

  let(:multi_day_meeting) do
    create_calendar_meeting('Trofeo Multi', [today, today - 1.day, Date.new(2026, 11, 28)], events: %w[100SL 50FA])
  end
  let(:no_sessions_meeting) { create_calendar_meeting('Trofeo Solo Data', [], header_date: today) }
  let(:upcoming_meeting) { create_calendar_meeting('Trofeo Futuro', [Date.new(2027, 1, 10), Date.new(2026, 12, 20)]) }
  let(:past_meeting) { create_calendar_meeting('Trofeo Passato', [Date.new(2026, 12, 6)]) }
  let(:cancelled_meeting) { create_calendar_meeting('Trofeo Annullato', [Date.new(2026, 12, 27)], events: %w[100SL], cancelled: true) }
  let(:all_meetings) { [past_meeting, multi_day_meeting, no_sessions_meeting, upcoming_meeting, cancelled_meeting] }

  # Creates a meeting with its calendar row, plus a session for each date, each one with the specified events.
  # The header date (default: first session date) is required when there are no sessions.
  def create_calendar_meeting(description, dates, events: [], meeting_place: 'VIA MIOLA, 19 - Saronno', **meeting_options)
    meeting = FactoryBot.create(:meeting, season:, description:, header_date: dates.min, edition_type: GogglesDb::EditionType.none,
                                          **meeting_options)
    dates.each_with_index do |scheduled_date, index|
      meeting_session = FactoryBot.create(:meeting_session, meeting:, scheduled_date:, session_order: index + 1)
      # (Created in reverse order, to check the sorting)
      events.each_with_index.to_a.reverse_each do |code, event_index|
        FactoryBot.create(:meeting_event, meeting_session:, event_order: event_index + 1, event_type: GogglesDb::EventType.find_by!(code:))
      end
    end
    FactoryBot.create(:calendar, meeting:, season:, meeting_place:)
    meeting
  end

  # Returns the CalendarMonth::Entry of the specified meeting
  def entry_for(meeting)
    calendar_month.entries.find { |entry| entry.meeting.id == meeting.id }
  end

  # Returns the CalendarMonth::Day of the specified date
  def day_for(date)
    calendar_month.weeks.flatten.find { |day| day.date == date }
  end

  before do
    travel_to(today.in_time_zone.change(hour: 12))
    all_meetings
  end
end
