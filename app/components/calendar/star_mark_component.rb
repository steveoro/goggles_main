# frozen_string_literal: true

#
# = Calendar components module
#
module Calendar
  #
  # = Calendar::StarMarkComponent
  #
  # Renders the small star shown on the chips of a meeting which has been tagged as interesting
  # by the current user or by one of the user's teams. Renders nothing otherwise.
  #
  # Used both by the chips of the month grid and by the Turbo Streams that keep them updated
  # (see app/views/taggings).
  #
  class StarMarkComponent < ViewComponent::Base
    # Creates a new ViewComponent
    #
    # == Params
    # - <tt>:starred</tt> +true+ to render the mark (*required*)
    #
    def initialize(starred:)
      @starred = starred
    end

    # Skips rendering unless the meeting is actually starred
    def render?
      @starred.present?
    end

    # Inline rendering
    def call
      tag.i(class: 'fa fa-star', role: 'img', 'aria-label': t('calendars.dashboard.starred_title'))
    end
  end
end
