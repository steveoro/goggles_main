# frozen_string_literal: true

#
# = Calendar components module
#
module Calendar
  #
  # = Calendar::MonthComponent
  #
  # Renders a whole month of the meeting calendar: month navigation, grid of the days (Monday first)
  # with a chip for each meeting held on each day, and the list of all the meetings of the month.
  #
  # The companion Stimulus controller (<tt>calendar-month</tt>) filters the list by day; no additional
  # requests are needed because everything is already in the page.
  #
  # Any content given as a block is added to the navigation toolbar:
  #
  #   = render(Calendar::MonthComponent.new(...)) do
  #     = render(Grid::FilterShowButtonComponent.new)
  #
  class MonthComponent < ViewComponent::Base
    # Parameter format for the month links
    MONTH_PARAM_FORMAT = '%Y-%m'

    # Creates a new ViewComponent
    #
    # == Params
    # - <tt>:calendar_month</tt> the CalendarMonth to be displayed (*required*)
    # - <tt>:current_user</tt> valid User instance to which the star buttons will be linked to (*required*)
    # - <tt>:managed_teams</tt> list of Teams managed by the current user; the team star buttons
    #   are rendered only when there are some
    # - <tt>:starred_meeting_ids</tt> array of the Meeting IDs already tagged by the current user or by the user's teams
    #
    def initialize(calendar_month:, current_user:, managed_teams: nil, starred_meeting_ids: nil)
      @calendar_month = calendar_month
      @current_user = current_user
      @managed_teams = managed_teams
      @starred_meeting_ids = starred_meeting_ids || []
    end

    # Skips rendering unless the required parameters are set
    def render?
      @calendar_month.is_a?(CalendarMonth) && @current_user.is_a?(GogglesDb::User)
    end

    protected

    delegate :entries, :weeks, to: :@calendar_month

    # Localized month & year (i.e.: "Dicembre 2026")
    def title
      l(@calendar_month.month, format: '%B %Y').upcase_first
    end

    # List heading when no day is selected
    def heading
      t('calendars.month.heading', label: t('calendars.month.whole_month'), count: entries.size)
    end

    # Localized abbreviated names of the days, Monday first
    def weekday_names
      t('date.abbr_day_names').rotate
    end

    # Path to the specified month; +nil+ without a month
    def month_path(month)
      calendars_current_path(month: month.strftime(MONTH_PARAM_FORMAT)) if month
    end

    # Renders the link to a month nearby, or a disabled one (without href) when there is none.
    def month_link(month, dom_id, icon, label)
      tag.a(id: dom_id, href: month_path(month), class: ['btn btn-sm btn-outline-primary', { disabled: month.nil? }],
            title: label, 'aria-label': label, 'aria-disabled': month.nil? || nil) do
        tag.i(class: "fa fa-#{icon}", 'aria-hidden': true)
      end
    end

    # Card component for the specified entry
    def meeting_card(entry)
      Calendar::MeetingCardComponent.new(entry:, current_user: @current_user, managed_teams: @managed_teams)
    end
  end
end
