# frozen_string_literal: true

# Sets up @unexpired_calendars & @expired_calendars with any row depending if the corresponding meeting is already expired or not
Given('there are at least {int} calendar rows available') do |tot_calendar_rows|
  @unexpired_calendars ||= []
  @expired_calendars ||= []
  # In September, new season starts without any Meetings or results, so we won't join the tables
  # and instead add any required meeting manually here:
  # (The following matches more closely what's been done by the calendar controller)
  last_season_id = GogglesDb::LastSeasonId.limit(1).pick(:id)
  last_season = GogglesDb::Season.find_by(id: last_season_id)
  # Alternatively:
  # last_season = GogglesDb::Season.last_season_by_type(GogglesDb::SeasonType.mas_fin)
  GogglesDb::Calendar.for_season(last_season).each do |calendar|
    if calendar.meeting && calendar.meeting.header_date >= Time.zone.today # unexpired
      @unexpired_calendars << calendar
    elsif calendar.meeting
      @expired_calendars << calendar
      # Ignore any calendar row w/o a meeting link
    end
  end
  remaining_required_rows = tot_calendar_rows - @unexpired_calendars.count - @expired_calendars.count
  remaining_required_rows = 0 if remaining_required_rows.negative?
  days_until_end_of_season = (last_season.end_date - 30.days - Time.zone.today).to_i

  remaining_required_rows.times do
    random_date = Time.zone.today + (days_until_end_of_season * rand).to_i.days
    fixture_meeting = FactoryBot.create(:meeting, season: last_season, header_date: random_date)
    calendar = FactoryBot.create(:calendar, meeting: fixture_meeting)
    if fixture_meeting.header_date >= Time.zone.today # unexpired
      @unexpired_calendars << calendar
    else
      @expired_calendars << calendar
    end
  end
end

# Fills @unexpired_calendars with any additional row
Given('at least {int} calendar rows are not expired') do |tot_calendar_rows|
  @unexpired_calendars ||= []
  # (See note above)
  # (The following matches more closely what's been done by the calendar controller)
  last_season_id = GogglesDb::LastSeasonId.limit(1).pick(:id)
  last_season = GogglesDb::Season.find_by(id: last_season_id)
  # Alternatively:
  # last_season = GogglesDb::Season.last_season_by_type(GogglesDb::SeasonType.mas_fin)
  remaining_required_rows = tot_calendar_rows - @unexpired_calendars.count
  remaining_required_rows = 0 if remaining_required_rows.negative?
  days_until_end_of_season = (last_season.end_date - 60.days - Time.zone.today).to_i

  remaining_required_rows.times do
    random_date = Time.zone.today + (days_until_end_of_season * rand).to_i.days
    unexpired_meeting = FactoryBot.create(
      :meeting,
      season: last_season,
      header_date: random_date
    )
    @unexpired_calendars << FactoryBot.create(:calendar, meeting: unexpired_meeting)
  end
end

# Fills @expired_calendars with any additional row
Given('at least {int} calendar rows are expired') do |tot_calendar_rows|
  @expired_calendars ||= []
  # Consider last season *including* results (NOTE: cfr. app/controllers/application_controller.rb:342)
  # (The following matches more closely what's been done by the calendar controller)
  last_season_id = GogglesDb::LastSeasonId.limit(1).pick(:id)
  last_season = GogglesDb::Season.find_by(id: last_season_id)
  # Alternatively:
  # last_season = GogglesDb::Season.joins(meetings: :meeting_individual_results)
  #                                .last_season_by_type(GogglesDb::SeasonType.mas_fin)
  remaining_required_rows = tot_calendar_rows - @expired_calendars.count
  remaining_required_rows = 0 if remaining_required_rows.negative?
  days_from_start_of_season = (Time.zone.today - last_season.begin_date - 1.day).to_i

  remaining_required_rows.times do
    random_date = Time.zone.today - (days_from_start_of_season * rand).to_i.days
    expired_meeting = FactoryBot.create(
      :meeting,
      season: last_season,
      header_date: random_date
    )
    @expired_calendars << FactoryBot.create(:calendar, meeting: expired_meeting)
  end
end

# Relies on @unexpired_calendars & @current_user
Given('at least {int} calendar rows are already starred for me') do |tot_calendar_rows|
  expect(@unexpired_calendars).to be_present
  expect(@unexpired_calendars.count).to be >= tot_calendar_rows

  @unexpired_calendars.sample(tot_calendar_rows).each do |calendar|
    expect(calendar.meeting).to be_a(GogglesDb::Meeting).and be_valid
    already_starred = calendar.meeting.tags_by_user_list.include?("u#{@current_user.id}")
    next if already_starred

    calendar.meeting.tags_by_user_list.add("u#{@current_user.id}")
    calendar.meeting.save!
  end
end

# Rows with meetings in the month displayed by default: the current one (today counts as unexpired).
# Sets @month_calendars & adds them to @unexpired_calendars
Given('there are at least {int} unexpired calendar rows in the current month') do |tot_calendar_rows|
  today = Time.zone.today
  @month_calendars = ensure_calendar_rows(tot_calendar_rows, today..today.end_of_month)
  @unexpired_calendars = @unexpired_calendars.to_a | @month_calendars
end

# Adds rows to @expired_calendars; no rows are added on the first day of the month, which has no past days
Given('there are some expired calendar rows in the current month, if possible') do
  @expired_calendars ||= []
  today = Time.zone.today
  next if today == today.beginning_of_month

  @expired_calendars |= ensure_calendar_rows(2, today.beginning_of_month..today.yesterday)
end

# +which+: 'previous' or 'next'
Given('there is a calendar row in the {word} month') do |which|
  month = Time.zone.today >> (which == 'previous' ? -1 : 1)
  ensure_calendar_rows(1, month.all_month)
end

# Uses @month_calendars; sets @detailed_calendar
Given('one of the unexpired meetings of the current month has sessions and events') do
  @detailed_calendar = @month_calendars.find { |row| row.meeting.meeting_sessions.any? { |s| s.meeting_events.any? } }
  next if @detailed_calendar

  @detailed_calendar = create_calendar_row(rand(Time.zone.today..Time.zone.today.end_of_month))
  meeting = @detailed_calendar.meeting
  session = FactoryBot.create(:meeting_session, meeting:, scheduled_date: meeting.header_date)
  FactoryBot.create(:meeting_event_individual, meeting_session: session)
  meeting.meeting_sessions.reload
  @month_calendars << @detailed_calendar
  @unexpired_calendars |= [@detailed_calendar]
end
