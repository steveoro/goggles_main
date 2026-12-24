# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Calendar::MeetingCardComponent, type: :component do
  include Rails.application.routes.url_helpers

  include_context('calendar month with a meeting for each status')

  let(:current_user) { GogglesDb::User.first }

  # Renders the card of the specified meeting
  def render_card(meeting, managed_teams: [])
    render_inline(described_class.new(entry: entry_for(meeting), current_user:, managed_teams:))
  end

  context 'with a meeting held on several days,' do
    subject(:parsed_node) { render_card(multi_day_meeting) }

    let(:card) { parsed_node.at_css("#cal-card-#{multi_day_meeting.id}") }
    let(:body_id) { "cal-card-body-#{multi_day_meeting.id}" }

    it 'lists just the days in the displayed month' do
      expect(card['data-meeting-id']).to eq(multi_day_meeting.id.to_s)
      expect(card['data-days']).to eq('2026-12-12 2026-12-13')
      expect(card.at_css('.cal-card-days').text.strip).to eq('12–13 dic')
    end

    it 'uses the color of the upcoming meetings until the last day is over' do
      expect(card['class'].split).to contain_exactly('cal-card', 'bg-light-cyan2')
    end

    it 'includes the user star button, disabled because the meeting has already started' do
      expect(card.at_css("span.user-star#user-star-#{multi_day_meeting.id}")['data-row-id']).to eq(multi_day_meeting.id.to_s)
      expect(card.at_css(".user-star i#btn-row-star-#{multi_day_meeting.id}.disabled")).to be_present
    end

    it 'does not include the team star button without managed teams' do
      expect(card.at_css('.team-star')).to be_nil
    end

    it 'renders the full name & the city as the button that toggles the details' do
      button = card.at_css('button.cal-card-name')
      expect(button['data-toggle']).to eq('collapse')
      expect(button['data-target']).to eq("##{body_id}")
      expect(button['aria-expanded']).to eq('false')
      expect(button.text.squish).to eq("#{multi_day_meeting.decorate.display_label} – #{multi_day_meeting.swimming_pools.first.city.name}")
    end

    it 'lists the events of all the sessions, sorted by date & event order, inside the collapsed body' do
      expect(card.at_css(".collapse##{body_id}")['class'].split).not_to include('show')
      expect(card.css(".collapse##{body_id} .cal-session").map { |node| node.text.squish })
        .to eq(['sab 28 nov 100SL, 50FA', 'sab 12 dic 100SL, 50FA', 'dom 13 dic 100SL, 50FA'])
    end

    it 'lists the same events returned by the decorator' do
      expected = MeetingDecorator.decorate(GogglesDb::Meeting.find(multi_day_meeting.id)).hash_of_session_dates_and_event_type_codes
      expect(card.css('.cal-session').to_h { |node| [node['data-date'], node.at_css('.cal-session-events').text.strip.split(', ')] })
        .to eq(expected)
    end

    it 'includes the link to the meeting page inside the collapsed body' do
      link = card.at_css(".collapse##{body_id} a.cal-meeting-link")
      expect(link['href']).to eq(meeting_show_path(id: multi_day_meeting.id))
      expect(link.text.strip).to eq('Vai alla pagina della gara')
    end
  end

  context 'with an upcoming meeting without events,' do
    subject(:parsed_node) { render_card(upcoming_meeting, managed_teams: GogglesDb::Team.first(2)) }

    it 'includes both star buttons, enabled, when there are managed teams' do
      expect(parsed_node.at_css(".user-star a#btn-row-star-#{upcoming_meeting.id}")).to be_present
      expect(parsed_node.at_css("span.team-star#team-star-#{upcoming_meeting.id}")['data-row-id']).to eq(upcoming_meeting.id.to_s)
      expect(parsed_node.at_css(".team-star a#btn-team-star-#{upcoming_meeting.id}")).to be_present
    end

    it 'renders a single day label & just the dates of the sessions' do
      expect(parsed_node.at_css('.cal-card-days').text.strip).to eq('20 dic')
      expect(parsed_node.css('.cal-session').map { |node| node.text.squish }).to eq(['dom 20 dic –', 'dom 10 gen –'])
    end
  end

  context 'with a meeting held on non-consecutive days,' do
    let(:upcoming_meeting) do
      create_calendar_meeting('Trofeo Lungo', [19, 20, 26].map { |day| Date.new(2026, 12, day) })
    end

    it 'lists each day in the label' do
      expect(render_card(upcoming_meeting).at_css('.cal-card-days').text.strip).to eq('19, 20, 26 dic')
    end
  end

  context 'with a meeting without sessions,' do
    it 'uses its header date and the city from the calendar row' do
      parsed_node = render_card(no_sessions_meeting)
      expect(parsed_node.at_css('.cal-card')['data-days']).to eq('2026-12-13')
      expect(parsed_node.at_css('.cal-card-city').text.squish).to eq('– Saronno')
      expect(parsed_node.css('.cal-session').map { |node| node.text.squish }).to eq(['dom 13 dic –'])
    end
  end

  context 'with a meeting having sessions but no header date,' do
    let(:upcoming_meeting) do
      # (The header date is cleared afterwards because it's required by the calendar factory)
      create_calendar_meeting('Trofeo Senza Data', [Date.new(2026, 12, 20)]).tap { |meeting| meeting.update!(header_date: nil) }
    end

    it 'renders the card without any star button' do
      expect(upcoming_meeting.reload.header_date).to be_nil
      parsed_node = render_card(upcoming_meeting, managed_teams: GogglesDb::Team.first(2))
      expect(parsed_node.at_css("#cal-card-#{upcoming_meeting.id}")['data-days']).to eq('2026-12-20')
      expect(parsed_node.css('.cal-session').map { |node| node.text.squish }).to eq(['dom 20 dic –'])
      expect(parsed_node.at_css('.user-star, .team-star')).to be_nil
    end
  end

  context 'with a meeting already over,' do
    it 'is greyed out' do
      expect(render_card(past_meeting).at_css('.cal-card')['class'].split).to contain_exactly('cal-card', 'bg-light-grey')
    end
  end

  context 'with a cancelled meeting,' do
    subject(:parsed_node) { render_card(cancelled_meeting) }

    it 'is greyed out, with the name struck through and the badge' do
      expect(parsed_node.at_css('.cal-card.bg-light-grey')).to be_present
      expect(parsed_node.at_css('.cal-card-name del').text.strip).to eq(cancelled_meeting.decorate.display_label)
      expect(parsed_node.at_css('.cal-card-name .badge').text.strip)
        .to eq(I18n.t('activerecord.attributes.goggles_db/meeting.cancelled'))
    end

    it 'has no session lines but still includes the link to the meeting page' do
      expect(parsed_node.at_css('.cal-session')).to be_nil
      expect(parsed_node.at_css('a.cal-meeting-link')).to be_present
    end
  end

  context 'with an invalid entry,' do
    subject { render_inline(described_class.new(entry: nil, current_user:)).to_html }

    it_behaves_like('any subject that renders nothing')
  end

  context 'with an invalid user,' do
    subject { render_inline(described_class.new(entry: entry_for(past_meeting), current_user: nil)).to_html }

    it_behaves_like('any subject that renders nothing')
  end
end
