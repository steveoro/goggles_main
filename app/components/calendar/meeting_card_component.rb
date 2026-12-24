# frozen_string_literal: true

#
# = Calendar components module
#
module Calendar
  #
  # = Calendar::MeetingCardComponent
  #
  # Renders a meeting of the month as a compact card: star buttons, days in the month and name.
  # Tapping the name expands the card, showing the list of events for each session date & the link
  # to the meeting page.
  #
  # Render this just once for each meeting: the star buttons are updated by DOM ID through Turbo Streams
  # (see app/views/taggings).
  #
  class MeetingCardComponent < ViewComponent::Base
    # Creates a new ViewComponent
    #
    # == Params
    # - <tt>:entry</tt> the CalendarMonth::Entry to be displayed (*required*)
    # - <tt>:current_user</tt> valid User instance to which the star buttons will be linked to (*required*)
    # - <tt>:managed_teams</tt> list of Teams managed by the current user; the team star button
    #   is rendered only when there are some
    #
    def initialize(entry:, current_user:, managed_teams: nil)
      @entry = entry
      @current_user = current_user
      @managed_teams = managed_teams
    end

    # Skips rendering unless the required parameters are set
    def render?
      @entry.is_a?(CalendarMonth::Entry) && @current_user.is_a?(GogglesDb::User)
    end

    protected

    delegate :meeting, :days, :session_dates, :city_name, :cancelled?, to: :@entry

    # Memoized meeting ID
    def meeting_id
      @meeting_id ||= meeting.id
    end

    # DOM ID for the collapsible details
    def body_dom_id
      "cal-card-body-#{meeting_id}"
    end

    # Button toggling the tag for the current user
    def user_star_button
      Grid::RowStarButtonComponent.new(asset_row: meeting, current_user: @current_user)
    end

    # Button toggling the tag for one of the managed teams
    def team_star_button
      Grid::TeamStarButtonComponent.new(asset_row: meeting, current_user: @current_user, user_teams: @managed_teams)
    end

    # Background color, depending on the status of the whole meeting
    def css_class
      cancelled? || @entry.past? ? 'bg-light-grey' : 'bg-light-cyan2'
    end

    # Compact label for the days in the displayed month (i.e.: "13 dic", "12–13 dic" or "6, 7, 20, 21 feb")
    def days_label
      consecutive = days.many? && (days.last - days.first).to_i == days.size - 1
      numbers = consecutive ? "#{days.first.day}–#{days.last.day}" : days.map(&:day).join(', ')
      "#{numbers} #{l(days.first, format: '%b')}"
    end

    # Localized label for a session date (i.e.: "dom 13 dic")
    def session_label(date)
      l(date, format: '%a %-d %b')
    end

    # Comma-separated list of the event codes for the specified date; blank when there are none yet.
    def event_list(date)
      events_by_date[date]&.join(', ')
    end

    private

    # Hash of the event codes keyed by date, ordered by session & event.
    #
    # Same result as MeetingDecorator#hash_of_session_dates_and_event_type_codes but using just the
    # associations preloaded by CalendarMonth, since the decorator runs several queries for each meeting.
    def events_by_date
      @events_by_date ||= meeting.meeting_sessions.sort_by(&:session_order).each_with_object({}) do |session, result|
        (result[session.scheduled_date] ||= []).concat(session.meeting_events.sort_by(&:event_order).map { |event| event.event_type.label })
      end
    end
  end
end
