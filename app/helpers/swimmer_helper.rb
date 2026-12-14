# frozen_string_literal: true

# = SwimmerHelper
#
module SwimmerHelper
  # Returns the display label of a championship year (2026 => "2026/27").
  def season_trend_label(year)
    format('%<from>d/%<to>02d', from: year, to: (year + 1) % 100)
  end

  # Returns the display label for a timing expressed in hundredths of a second.
  def season_trend_timing(hundredths)
    Timing.new.from_hundredths(hundredths).to_s
  end

  # Returns the signed label of a timing difference expressed in hundredths of a second
  # (-142 => "-1\"42", 6025 => "+1'00\"25").
  def season_trend_delta(hundredths)
    minutes, remainder = hundredths.abs.divmod(6000)
    label = format('%<sec>d"%<hun>02d', sec: remainder / 100, hun: remainder % 100)
    label = format("%<min>d'%<rest>s", min: minutes, rest: label.rjust(5, '0')) if minutes.positive?
    "#{hundredths.negative? ? '-' : '+'}#{label}"
  end

  # Renders a timing difference as a marked-up label: faster (negative) differences
  # are tagged as improvements, slower ones as regressions. The marker never relies on
  # colour alone: the sign and the arrow carry the same meaning.
  #
  # == Params:
  # - hundredths: the timing difference; renders a placeholder when +nil+
  # - percent: optional relative difference, shown beside the timing
  def season_trend_delta_tag(hundredths, percent = nil)
    return tag.span('–', class: 'text-muted') if hundredths.nil?
    return tag.span('=', class: 'trend-same text-muted') if hundredths.zero?

    faster = hundredths.negative?
    # (Marker + timing never break apart; the percentage may wrap below them on narrow screens)
    parts = [tag.span("#{faster ? '▲' : '▼'} #{season_trend_delta(hundredths)}", class: 'text-nowrap')]
    parts << tag.small(format('%+.2f%%', percent), class: 'text-nowrap') if percent
    tag.span(safe_join(parts, ' '),
             class: faster ? 'trend-faster text-success' : 'trend-slower text-danger',
             title: t(faster ? 'swimmers.season_trend.faster' : 'swimmers.season_trend.slower'))
  end

  # Returns the data points for the trend chart of a SwimmerStats::SeasonTrend::Row,
  # one for each championship year, oldest first; years without results carry +nil+ timings.
  def season_trend_chart_points(row, years)
    years.sort.map do |year|
      stat = row.seasons[year]
      { season: season_trend_label(year), count: stat&.swims.to_i,
        best: stat&.best, avg: stat&.avg, worst: stat&.worst }
    end
  end

  # Returns the localized labels used by the trend chart of a single event.
  def season_trend_chart_labels(title)
    { best: t('swimmers.season_trend.best_timing'), avg: t('swimmers.history.stats.average'),
      worst: t('swimmers.season_trend.worst_timing'), swims: t('swimmers.season_trend.swims'), title: }
  end
end
