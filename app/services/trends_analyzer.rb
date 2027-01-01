# frozen_string_literal: true

# Computes the shape of the Trends page from Report + ReportEntry data.
# Everything is pre-aggregated by the reports pipeline, so this stays
# a light aggregator over the monthly/daily rows.
class TrendsAnalyzer
  # Number of most recent complete years used as the "normal" baseline.
  NORMAL_YEARS = 5

  # Rolling-window sizes on daily data.
  ROLLING_WINDOWS = [ 30, 90, 365 ].freeze

  def initialize(year: nil)
    @focus_year = year || Report.maximum(:year) || Date.current.year
  end

  attr_reader :focus_year

  # Years for which we have any Report row, newest first.
  def available_years
    @available_years ||= Report.distinct.order(year: :desc).pluck(:year)
  end

  # ---- Year-over-year monthly series -------------------------------
  # Returns { years: [...], months: [...], datasets: [{ year, temps, rain, wind_peak, wind_avg }] }
  def yoy_series
    years = available_years.first(6).sort
    months = (1..12).to_a
    reports = Report.where(year: years).order(:year, :month)
    grouped = reports.group_by(&:year)

    datasets = years.map do |y|
      by_month = grouped[y]&.index_by(&:month) || {}
      {
        year: y,
        temps: months.map { |m| c_to_f(by_month[m]&.month_mean_temp) },
        rain: months.map { |m| mm_to_in(by_month[m]&.total_rain) },
        wind_peak: months.map { |m| mps_to_mph(by_month[m]&.month_high_wind_speed) },
        wind_avg: months.map { |m| mps_to_mph(by_month[m]&.avg_wind_speed) },
        pressure_mean: months.map { |m| plausible_pressure(by_month[m]&.month_mean_pressure)&.round(1) }
      }
    end

    { years: years, months: months, datasets: datasets }
  end

  # ---- Rolling-window daily series --------------------------------
  # Returns { labels: [dates], temp_series: [avg30, avg90, avg365], rain_cumulative }
  def rolling_series
    daily = ReportEntry
      .joins(:report)
      .where(hour: nil)
      .order("reports.year, reports.month, day")
      .pluck(Arel.sql("reports.year"), Arel.sql("reports.month"), :day, :mean_temp, :rain, :mean_pressure, :high_pressure, :low_pressure)

    dated = daily.filter_map do |year, month, day, mean_c, rain_mm, mean_pressure, high_pressure, low_pressure|
      next unless Date.valid_date?(year, month, day)
      {
        date: Date.new(year, month, day),
        mean_f: mean_c ? c_to_f(mean_c) : nil,
        rain_in: rain_mm ? mm_to_in(rain_mm) : 0.0,
        mean_pressure: usable_daily_pressure(mean_pressure, high_pressure, low_pressure)
      }
    end

    labels = dated.map { |d| d[:date].to_s }
    temps = dated.map { |d| d[:mean_f] }
    pressures = dated.map { |d| d[:mean_pressure] }

    temp_series = ROLLING_WINDOWS.map do |w|
      {
        label: "#{w}-day mean temp",
        window: w,
        data: rolling_average(temps, w).map { |v| v&.round(2) }
      }
    end

    pressure_series = ROLLING_WINDOWS.map do |w|
      {
        label: "#{w}-day mean pressure",
        window: w,
        data: rolling_average(pressures, w).map { |v| v&.round(1) }
      }
    end

    # Cumulative rainfall for the focus year.
    year_daily = dated.select { |d| d[:date].year == focus_year }
    rain_cumulative = {
      labels: year_daily.map { |d| d[:date].strftime("%b %-d") },
      data: cumulative(year_daily.map { |d| d[:rain_in] || 0.0 }).map { |v| v.round(2) }
    }

    { labels: labels, temps: temp_series, pressures: pressure_series, rain_cumulative: rain_cumulative }
  end

  # ---- Anomaly summary cards --------------------------------------
  # Compares the focus year through its latest recorded day with the same
  # calendar span in each normal year. A January 1 reading is not scored
  # against a full January monthly total.
  # Returns array of { label, value, unit, secondary, trend, trend_label }
  def anomalies
    normal_years = complete_normal_years
    return [] if normal_years.empty?

    rows_by_year = daily_rows_by_year([ focus_year ] + normal_years)
    focus_days = rows_by_year[focus_year] || []
    return [] if focus_days.empty?

    through = focus_days.last[:date]
    focus = summarize_period(focus_days)
    baselines = normal_years.filter_map do |year|
      days = (rows_by_year[year] || []).select { |row| on_or_before_anniversary?(row[:date], through) }
      next if days.empty?

      summarize_period(days)
    end
    return [] if baselines.empty?

    cards = []

    if focus[:mean_temp_c] && (baseline_temp = average_of(baselines, :mean_temp_c))
      delta_f = c_to_f(focus[:mean_temp_c]) - c_to_f(baseline_temp)
      cards << anomaly_card(
        label: "vs #{baselines.length}-year normal",
        title: "Temperature",
        value: format_delta(delta_f, "°"),
        secondary: "focus #{c_to_f(focus[:mean_temp_c]).round(1)}° · normal #{c_to_f(baseline_temp).round(1)}°",
        delta: delta_f,
        positive_label: "warmer",
        negative_label: "cooler"
      )
    end

    if focus[:rain_mm] && (baseline_rain = average_of(baselines, :rain_mm)) && baseline_rain > 0
      focus_in = mm_to_in(focus[:rain_mm])
      normal_in = mm_to_in(baseline_rain)
      delta_in = focus_in - normal_in
      cards << anomaly_card(
        label: "vs #{baselines.length}-year normal",
        title: "Rainfall",
        value: format_delta(delta_in, " in"),
        secondary: "focus #{focus_in.round(2)} in · normal #{normal_in.round(2)} in",
        delta: delta_in,
        positive_label: "wetter",
        negative_label: "drier"
      )
    end

    if focus[:wind_mps] && (baseline_wind = average_of(baselines, :wind_mps))
      focus_mph = mps_to_mph(focus[:wind_mps])
      normal_mph = mps_to_mph(baseline_wind)
      delta_mph = focus_mph - normal_mph
      cards << anomaly_card(
        label: "vs #{baselines.length}-year normal",
        title: "Wind",
        value: format_delta(delta_mph, " mph"),
        secondary: "focus #{focus_mph.round(1)} mph · normal #{normal_mph.round(1)} mph",
        delta: delta_mph,
        positive_label: "windier",
        negative_label: "calmer"
      )
    end

    if focus[:pressure] && (baseline_pressure = average_of(baselines, :pressure))
      delta_hpa = focus[:pressure] - baseline_pressure
      cards << anomaly_card(
        label: "vs #{baselines.length}-year normal",
        title: "Pressure",
        value: format_delta(delta_hpa, " hPa"),
        secondary: "focus #{focus[:pressure].round(1)} hPa · normal #{baseline_pressure.round(1)} hPa",
        delta: delta_hpa,
        positive_label: "higher",
        negative_label: "lower"
      )
    end

    cards
  end

  private

  def complete_normal_years
    current = Date.current.year
    (available_years - [ current, focus_year ]).first(NORMAL_YEARS)
  end

  def daily_rows_by_year(years)
    ReportEntry
      .joins(:report)
      .where(hour: nil, reports: { year: years })
      .order("reports.year, reports.month, report_entries.day")
      .pluck(Arel.sql("reports.year"), Arel.sql("reports.month"), :day, :mean_temp, :rain, :avg_wind_speed, :mean_pressure, :high_pressure, :low_pressure)
      .filter_map do |row_year, month, day, mean_temp, rain, avg_wind, mean_pressure, high_pressure, low_pressure|
        next unless Date.valid_date?(row_year, month, day)

        {
          date: Date.new(row_year, month, day),
          mean_temp: mean_temp,
          rain_mm: rain,
          avg_wind_speed: avg_wind,
          mean_pressure: usable_daily_pressure(mean_pressure, high_pressure, low_pressure)
        }
      end
      .group_by { |row| row[:date].year }
  end

  def summarize_period(days)
    temps = days.map { |d| d[:mean_temp] }.compact
    winds = days.map { |d| d[:avg_wind_speed] }.compact
    pressures = days.map { |d| d[:mean_pressure] }.compact
    {
      mean_temp_c: temps.any? ? temps.sum / temps.size : nil,
      rain_mm: days.sum { |d| d[:rain_mm].to_f },
      wind_mps: winds.any? ? winds.sum / winds.size : nil,
      pressure: pressures.any? ? pressures.sum / pressures.size : nil
    }
  end

  def average_of(rows, key)
    values = rows.map { |row| row[key] }.compact
    return nil if values.empty?

    values.sum / values.size
  end

  def on_or_before_anniversary?(date, through)
    anniversary = anniversary_in_year(through, date.year)
    date <= anniversary
  end

  def anniversary_in_year(date, year)
    Date.new(year, date.month, date.day)
  rescue Date::Error
    Date.new(year, date.month, -1)
  end

  def plausible_pressure(hpa)
    SeaLevelPressure.plausible?(hpa) ? hpa : nil
  end

  # A dropout that hits only the day's low can still pull the mean into a
  # range that looks numeric but is not weather (882 hPa beside a 0 hPa low).
  def usable_daily_pressure(mean, high, low)
    return nil unless SeaLevelPressure.plausible?(mean)
    return nil if high.present? && !SeaLevelPressure.plausible?(high)
    return nil if low.present? && !SeaLevelPressure.plausible?(low)

    mean
  end

  def anomaly_card(title:, label:, value:, secondary:, delta:, positive_label:, negative_label:)
    trend = if delta.abs < 0.05
      :flat
    else
      delta.positive? ? :up : :down
    end
    trend_label = case trend
    when :flat then "unchanged"
    when :up then positive_label
    when :down then negative_label
    end
    {
      title: title,
      label: label,
      value: value,
      secondary: secondary,
      trend: trend,
      trend_label: trend_label
    }
  end

  def format_delta(value, unit)
    sign = value >= 0 ? "+" : ""
    "#{sign}#{value.round(2)}#{unit}"
  end

  def rolling_average(series, window)
    return [] if series.empty?
    result = Array.new(series.length)
    series.each_with_index do |_, i|
      slice = series[[ i - window + 1, 0 ].max..i].compact
      result[i] = slice.any? ? (slice.sum.to_f / slice.length) : nil
    end
    result
  end

  def cumulative(series)
    total = 0.0
    series.map { |v| total += v || 0.0; total }
  end

  def c_to_f(celsius)
    return nil unless celsius
    celsius * 9.0 / 5.0 + 32
  end

  def mm_to_in(mm)
    return nil unless mm
    mm / 25.4
  end

  def mps_to_mph(mps)
    return nil unless mps
    mps * 2.23694
  end
end
