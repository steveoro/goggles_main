# frozen_string_literal: true

#
# = Calendar components module
#
module Calendar
  #
  # = Calendar::DayCellComponent
  #
  # Renders a single day of the month grid, with a chip for each meeting held on that day.
  # The days outside the month are rendered as empty cells.
  #
  # Tapping the cell filters the list of meetings; tapping a chip opens also the details of its meeting
  # (see the <tt>calendar-month</tt> Stimulus controller). On touch screens the chips don't take any taps
  # (see calendars.scss), so the whole cell selects the day. The day number is the actual toggle button
  # of the cell, for the keyboard & the screen readers.
  #
  class DayCellComponent < ViewComponent::Base
    # Creates a new ViewComponent
    #
    # == Params
    # - <tt>:day</tt> the CalendarMonth::Day to be displayed (*required*)
    # - <tt>:starred_meeting_ids</tt> array of the Meeting IDs already tagged by the current user or by the user's teams
    #
    def initialize(day:, starred_meeting_ids: nil)
      @day = day
      @starred_meeting_ids = starred_meeting_ids || []
    end

    # Skips rendering unless the required parameter is set
    def render?
      @day.is_a?(CalendarMonth::Day)
    end

    protected

    delegate :date, :entries, :in_month?, to: :@day

    # CSS modifiers for the cell
    def css_class
      class_names('cal-day--out': !in_month?, 'cal-day--today': in_month? && @day.today?)
    end

    # HTML attributes that make the cell selectable (none when outside the month).
    #
    # The heading for the filtered list is prepared here, so that the Stimulus controller doesn't have
    # to deal with any localized text.
    def html_options
      return { data: { date: date.iso8601 } } unless in_month?

      { data: { date: date.iso8601, heading:, calendar_month_target: 'day', action: 'click->calendar-month#selectDay' } }
    end

    # List heading for this day (i.e.: "Domenica 13 dicembre · 2 gare")
    def heading
      t('calendars.month.heading', label: l(date, format: '%A %-d %B').upcase_first, count: entries.size)
    end

    # CSS classes for the chip of the specified entry. The status depends on the day of the cell, so that
    # a meeting held on several days can have both past & upcoming chips.
    def chip_css_class(entry)
      class_names(@day.past? || entry.cancelled? ? 'bg-light-grey' : 'bg-light-cyan2',
                  'cal-chip--past': @day.past?, 'cal-chip--cancelled': entry.cancelled?)
    end

    # +true+ if the meeting has been tagged by the current user or by one of the user's teams
    def starred?(entry)
      @starred_meeting_ids.include?(entry.meeting.id)
    end
  end
end
