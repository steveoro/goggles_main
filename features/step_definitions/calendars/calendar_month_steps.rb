# frozen_string_literal: true

# Steps for the month view of the current calendar page.
#
# NOTE: Capybara is configured to find also the hidden nodes, so any check on what the user
# actually sees must specify "visible: :visible".

Then('I see the month view of the current month') do
  today = Time.zone.today
  wait_for_month_view
  expect(find_by_id('month-title')).to have_text(I18n.l(today, format: '%B %Y').upcase_first)

  weekdays = find_all('.cal-grid .cal-weekday', visible: :visible, count: 7).map { |node| node.text.downcase }
  expect(weekdays).to eq(I18n.t('date.abbr_day_names').rotate.map(&:downcase))

  expect(page).to have_css('.cal-grid .cal-day:not(.cal-day--out)', visible: :visible, count: today.end_of_month.day)
  expect(find_all('.cal-grid .cal-day').count % 7).to eq(0)
  expect(page).to have_css(".cal-day--today[data-date='#{today.iso8601}']", visible: :visible)
end

# Uses @month_calendars
Then('each meeting of the current month is shown both as a chip and as a card') do
  show_whole_month
  expect(@month_calendars).to be_present
  narrow_screen = page.evaluate_script('window.innerWidth') < 768

  @month_calendars.each do |calendar|
    meeting = calendar.meeting
    chip = find(".cal-chip[data-meeting-id='#{meeting.id}'][data-date='#{meeting.header_date.iso8601}']",
                visible: :visible)
    expect(chip).to have_css('.cal-chip-city', visible: :visible)
    # Phones show just the city name:
    expect(chip).to have_css('.cal-chip-name', visible: narrow_screen ? :hidden : :visible)
    find_by_id("cal-card-#{meeting.id}", visible: :visible)
  end

  chip_ids = find_all('.cal-chip').pluck('data-meeting-id').uniq
  card_ids = find_all('.cal-card', visible: :visible).pluck('data-meeting-id')
  expect(card_ids).to match_array(chip_ids)
  expect(find_by_id('month-list-heading'))
    .to have_text(I18n.t('calendars.month.heading', label: I18n.t('calendars.month.whole_month'), count: card_ids.size))
end

# Sets @tapped_date; prefers a day which actually filters out some meetings of the month
When('I tap on a day of the month having some meetings') do
  show_whole_month
  total = find_all('.cal-card').count
  counts = find_all('.cal-chip').pluck('data-date').tally
  expect(counts).to be_present
  filtering = counts.select { |_date, count| count < total }
  @tapped_date = (filtering.presence || counts).keys.sample
  step('I tap again on the same day')
end

# Uses @tapped_date
When('I tap again on the same day') do
  wait_for_scroll_end
  # (The day number, because a tap on a chip has a different action)
  find(".cal-day[data-date='#{@tapped_date}'] .cal-day-num", visible: :visible).click
end

# Uses @tapped_date
Then('only the meetings of that day are listed') do
  cell = find(".cal-day--selected[data-date='#{@tapped_date}']", visible: :visible)
  meeting_ids = cell.find_all('.cal-chip').pluck('data-meeting-id')
  expect(page).to have_css('.cal-card', visible: :visible, count: meeting_ids.size)
  expect(find_all('.cal-card', visible: :visible).pluck('data-meeting-id')).to match_array(meeting_ids)

  label = I18n.l(Date.iso8601(@tapped_date), format: '%A %-d %B').upcase_first
  expect(find_by_id('month-list-heading'))
    .to have_text(I18n.t('calendars.month.heading', label:, count: meeting_ids.size))
  expect(page).to have_css('#month-show-all', visible: :visible)
end

Then('the meetings of the whole month are listed') do
  total = find_all('.cal-card').count
  expect(page).to have_css('.cal-card', visible: :visible, count: total)
  expect(page).to have_no_css('.cal-day--selected')
  expect(page).to have_no_css('#month-show-all', visible: :visible)
  expect(find_by_id('month-list-heading'))
    .to have_text(I18n.t('calendars.month.heading', label: I18n.t('calendars.month.whole_month'), count: total))
end

When('I tap on the button to show the whole month') do
  wait_for_scroll_end
  find_by_id('month-show-all', visible: :visible).click
end

When('I tap on a day of the month without meetings') do
  show_whole_month
  empty_day = find_all('.cal-day:not(.cal-day--out)').find { |cell| cell.has_no_css?('.cal-chip', wait: 0) }
  expect(empty_day).to be_present
  @tapped_date = empty_day['data-date']
  step('I tap again on the same day')
end

Then('I see that there are no meetings on that day') do
  expect(find_by_id('month-no-meetings', visible: :visible)).to have_text(I18n.t('calendars.month.no_meetings_on_day'))
  expect(page).to have_no_css('.cal-card', visible: :visible)
end
# -----------------------------------------------------------------------------

# Uses @month_calendars; sets @tapped_date & @tapped_meeting_id
When('I tap on the chip of one of the meetings of the month') do
  show_whole_month
  meeting = @month_calendars.sample.meeting
  @tapped_meeting_id = meeting.id
  @tapped_date = meeting.header_date.iso8601
  expect(page).to have_no_css("#cal-card-body-#{meeting.id}", visible: :visible)
  chip = find(".cal-chip[data-meeting-id='#{meeting.id}'][data-date='#{@tapped_date}']", visible: :visible)
  # On touch screens the chips ignore the pointer, so the tap is received by the day cell: a plain click
  # on the node would be refused by the driver ("click intercepted"), hence the tap by coordinates.
  page.driver.browser.action.move_to(chip.native).click.perform
end

# Uses @tapped_meeting_id
# (On touch screens a tap on a chip just selects its day: the card gets expanded by tapping its name.)
Then('the card of the tapped meeting is expanded, unless on a touch screen') do
  if page.evaluate_script("window.matchMedia('(pointer: coarse)').matches")
    expect(page).to have_no_css("#cal-card-body-#{@tapped_meeting_id}", visible: :visible)
  else
    find("#cal-card-body-#{@tapped_meeting_id}.collapse.show", visible: :visible)
  end
end

# Uses @detailed_calendar; sets @tapped_meeting_id
When('I tap on the name of the meeting with sessions and events') do
  show_whole_month
  @tapped_meeting_id = @detailed_calendar.meeting_id
  expect(page).to have_no_css("#cal-card-body-#{@tapped_meeting_id}", visible: :visible)
  find("#cal-card-#{@tapped_meeting_id} .cal-card-name", visible: :visible).click
end

# Uses @detailed_calendar
Then('I see the sessions and events of that meeting with the link to its page') do
  meeting = @detailed_calendar.meeting
  body = find("#cal-card-body-#{meeting.id}.collapse.show", visible: :visible)
  meeting.meeting_sessions.reload.each do |session|
    line = body.find(".cal-session[data-date='#{session.scheduled_date.iso8601}']", visible: :visible)
    session.meeting_events.each { |event| expect(line.find('.cal-session-events')).to have_text(event.event_type.label) }
  end
  link = body.find('a.cal-meeting-link', visible: :visible)
  expect(link).to have_text(I18n.t('calendars.month.open_meeting'))
  expect(link[:href]).to include(meeting_show_path(id: meeting.id))
end

# Uses @tapped_meeting_id
When('I tap again on the name of that meeting') do
  wait_for_scroll_end
  find("#cal-card-#{@tapped_meeting_id} .cal-card-name", visible: :visible).click
end

# Uses @tapped_meeting_id
Then('the card of that meeting is collapsed') do
  find("#cal-card-#{@tapped_meeting_id} .cal-card-name.collapsed", visible: :visible)
  expect(page).to have_css("#cal-card-body-#{@tapped_meeting_id}.collapse:not(.show)", visible: :hidden)
end
# -----------------------------------------------------------------------------

# Uses @chosen_calendar_row_id
Then('the chips of the chosen meeting {word} the star mark') do |verb|
  expect(page).to have_css(".cal-chip[data-meeting-id='#{@chosen_calendar_row_id}']", visible: :visible)
  mark_selector = ".cal-star-mark-#{@chosen_calendar_row_id} i.fa-star"
  if verb == 'show'
    expect(page).to have_css(mark_selector, visible: :visible)
  else
    expect(page).to have_no_css(mark_selector)
  end
end

Then('there are no team star buttons on the meeting cards') do
  find_calendar_rows
  expect(page).to have_no_css('#data-grid span.team-star')
  expect(page).to have_no_css('#month-meetings [id^="btn-team-star-"]')
end
# -----------------------------------------------------------------------------

When('I click on the {string} month link') do |link_name|
  wait_for_month_view
  wait_for_scroll_end
  dom_id = { 'previous' => 'month-prev', 'next' => 'month-next', 'today' => 'month-today' }.fetch(link_name)
  find_by_id(dom_id, visible: :visible).click
end

# +which+: 'previous', 'current' or 'next'
Then('I see the {word} month in the month view') do |which|
  offset = { 'previous' => -1, 'current' => 0, 'next' => 1 }.fetch(which)
  month = Time.zone.today.beginning_of_month >> offset
  # (Title first: it waits for the new page to be rendered)
  expect(page).to have_css('#month-title', text: I18n.l(month, format: '%B %Y').upcase_first, visible: :visible)
  expect(page).to have_current_path(calendars_current_path(month: month.strftime('%Y-%m')))
  wait_for_month_view
end

When('I browse to the {word} month of the calendar range') do |which|
  calendar_month = CalendarMonth.new(season_ids: calendar_season_ids)
  month = which == 'first' ? calendar_month.first_month : calendar_month.last_month
  visit(calendars_current_path(month: month.strftime('%Y-%m')))
  wait_for_month_view
end

Then('the {string} month link is disabled') do |link_name|
  dom_id = 'month-prev'
  other_id = 'month-next'
  dom_id, other_id = other_id, dom_id if link_name == 'next'
  link = find("a##{dom_id}.disabled[aria-disabled='true']", visible: :visible)
  expect(link[:href]).to be_blank
  expect(find_by_id(other_id, visible: :visible)[:href]).to include(calendars_current_path)
end
# -----------------------------------------------------------------------------

# Uses @month_calendars; sets @searched_calendar
When('I search the calendar for the name of one of the meetings of the month') do
  wait_for_month_view
  @searched_calendar = @month_calendars.sample
  find('#filter-show-btn .btn', visible: :visible).click
  # (Wait for the end of the collapse animation before typing)
  find_by_id('filter-panel', class: %w[collapse show], visible: :visible)
  fill_in('calendars_grid_meeting_name', with: @searched_calendar.meeting_name)
  find('#filter-panel .datagrid-submit', visible: :visible).click
end

# Uses @searched_calendar
Then('I see the search results list including that meeting') do
  find('section#calendar-search-title a#back-to-month', visible: :visible)
  expect(page).to have_no_css('#calendar-month')
  expect(page).to have_css("#data-grid table.table tbody a[href*='#{meeting_show_path(id: @searched_calendar.meeting_id)}']",
                           visible: :visible)
end

When('I click on the link to go back to the month view') do
  find('a#back-to-month', visible: :visible).click
end
