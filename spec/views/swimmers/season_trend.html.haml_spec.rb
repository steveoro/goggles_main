# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'swimmers/season_trend.html.haml' do
  subject(:page) { Nokogiri::HTML.fragment(rendered) }

  let(:fixture_row) { GogglesDb::Swimmer.first(150).sample }
  let(:base_year) { 2017 }
  let(:event_type) { GogglesDb::EventType.find_by(code: '100SL') }
  let(:other_event_type) { GogglesDb::EventType.find_by(code: '50FA') }
  let(:pool25) { GogglesDb::PoolType::MT_25_ID }
  let(:dom_key) { "#{event_type.id}-#{pool25}" }

  def swim(year, date, hundredths, points: nil, event: event_type)
    { event_type_id: event.id, pool_type_id: pool25, year:, date: Date.parse(date), hundredths:, points: }
  end

  def render_with(rows)
    assign(:swimmer, fixture_row)
    assign(:base_year, base_year)
    assign(:trend, SwimmerStats::SeasonTrend.new(swimmer: fixture_row, base_year:, rows:))
    render
  end

  context 'when rendering with data,' do
    before do
      render_with(
        [
          swim(2017, '2017-11-05', 6150, points: 700.0),
          swim(2017, '2018-02-10', 6100),
          swim(2016, '2017-01-15', 6200),
          swim(2015, '2016-02-07', 6050),
          swim(2016, '2017-01-15', 3300, event: other_event_type)
        ]
      )
    end

    it 'shows the page title with a link back to the swimmer radiography' do
      node = page.at_css('section#swimmer-season-trend-title h4 a#back-to-parent')
      expect(node.attributes['href'].value).to eq(swimmer_show_path(fixture_row))
    end

    it 'includes the swimmer complete name' do
      expect(page.at_css('section#swimmer-season-trend #swimmer-name').text).to eq(fixture_row.complete_name)
    end

    it 'shows the reference season' do
      expect(page.at_css('#base-year').text).to include('2017/18')
    end

    it 'renders the base year selection form with the current value' do
      expect(page.at_css('form#season-trend-form input#base_year')['value']).to eq('2017')
    end

    it 'renders a summary row for each event swum in the reference season' do
      expect(page.css('table#season-trend-current tbody tr.trend-row').count).to eq(1)
    end

    it 'links the event to its history page' do
      link = page.at_css("tr#trend-row-#{dom_key} td.event-name a")
      expect(link['href']).to eq(swimmer_history_path(id: fixture_row.id, event_type_id: event_type.id))
    end

    it 'shows the best timing with the number of swims' do
      expect(page.at_css("tr#trend-row-#{dom_key} td.best").text.squish).to eq("1'01\"00 (2)")
    end

    it 'shows the change versus the previous season as faster' do
      node = page.at_css("tr#trend-row-#{dom_key} td.vs-last")
      expect(node.text.squish).to include('-1"00', '-1.61%')
      expect(node.at_css('.trend-faster')).to be_present
    end

    it 'shows the gap to the 3-year best as slower' do
      node = page.at_css("tr#trend-row-#{dom_key} td.gap-3y")
      expect(node.text.squish).to include('+0"50')
      expect(node.at_css('.trend-slower')).to be_present
    end

    it 'shows the in-season progress' do
      expect(page.at_css("tr#trend-row-#{dom_key} td.in-season").text.squish).to include('-0"50')
    end

    it 'renders a collapsed detail row listing all four seasons' do
      node = page.at_css("tr#trend-detail-#{dom_key}.collapse")
      expect(node.css('table.trend-seasons tbody tr').map { |tr| tr.at_css('td.season').text.strip })
        .to eq(%w[2017/18 2016/17 2015/16 2014/15])
    end

    it 'shows best, average, worst and points for a season with results' do
      cells = page.css("tr#trend-detail-#{dom_key} table.trend-seasons tbody tr").first.css('td').map { |td| td.text.squish }
      expect(cells).to eq(['2017/18', '2', "1'01\"00", "1'01\"25", "1'01\"50", '700.0'])
    end

    it 'marks a season without results' do
      row = page.css("tr#trend-detail-#{dom_key} table.trend-seasons tbody tr").last
      expect(row['class']).to include('no-results')
    end

    it 'embeds the chart data, oldest season first' do
      node = page.at_css("tr#trend-detail-#{dom_key} [data-controller='season-trend-chart']")
      points = JSON.parse(node['data-season-trend-chart-points-value'])
      expect(points).to eq(
        [
          { 'season' => '2014/15', 'count' => 0, 'best' => nil, 'avg' => nil, 'worst' => nil },
          { 'season' => '2015/16', 'count' => 1, 'best' => 6050, 'avg' => 6050, 'worst' => 6050 },
          { 'season' => '2016/17', 'count' => 1, 'best' => 6200, 'avg' => 6200, 'worst' => 6200 },
          { 'season' => '2017/18', 'count' => 2, 'best' => 6100, 'avg' => 6125, 'worst' => 6150 }
        ]
      )
    end

    it 'includes a canvas as chart target' do
      expect(page.at_css("tr#trend-detail-#{dom_key} canvas[data-season-trend-chart-target='canvas']")).to be_present
    end

    it 'lists the events not swum in the reference season in a folded section' do
      node = page.at_css('#season-trend-others.collapse')
      expect(node.css('tr.trend-row').count).to eq(1)
    end

    it 'shows the number of events not swum in the reference season' do
      expect(page.at_css('#season-trend-others-title').text).to include(I18n.t('swimmers.season_trend.others', count: 1))
    end

    it 'shows the latest season and best timing of an event not swum in the reference season' do
      row = page.at_css("#season-trend-others tr#trend-row-#{other_event_type.id}-#{pool25}")
      expect([row.at_css('td.latest-season').text.squish, row.at_css('td.best').text.squish]).to eq(['2016/17', "0'33\"00 (1)"])
    end

    it 'does not show the empty-state message' do
      expect(page.at_css('#season-trend-empty')).not_to be_present
    end
  end
  #-- -------------------------------------------------------------------------
  #++

  context 'when the reference season has no results but the previous ones do,' do
    before { render_with([swim(2016, '2017-01-15', 6200)]) }

    it 'says that there are no results for the season yet' do
      expect(page.at_css('#season-trend-no-current').text).to include(I18n.t('swimmers.season_trend.no_current'))
    end

    it 'does not render the summary table' do
      expect(page.at_css('table#season-trend-current')).not_to be_present
    end

    it 'still lists the events of the previous seasons' do
      expect(page.css('#season-trend-others tr.trend-row').count).to eq(1)
    end
  end

  context 'when rendering without any result,' do
    before { render_with([]) }

    it 'shows the empty-state message' do
      expect(page.at_css('#season-trend-empty').text).to include(I18n.t('swimmers.season_trend.empty'))
    end

    it 'still renders the title, the swimmer name and the year form' do
      expect([page.at_css('section#swimmer-season-trend-title'), page.at_css('#swimmer-name'),
              page.at_css('form#season-trend-form')]).to all(be_present)
    end

    it 'renders no table' do
      expect(page.css('table')).to be_empty
    end
  end
end
