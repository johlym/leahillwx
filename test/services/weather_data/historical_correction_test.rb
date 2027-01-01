# frozen_string_literal: true

require "test_helper"

class WeatherData::HistoricalCorrectionTest < ActiveSupport::TestCase
  test "converts pre-cutover inch rain to millimeters and drops dropout pressure" do
    zone = ActiveSupport::TimeZone["America/Los_Angeles"]
    WeatherMeasurement.create!(
      reading_date_time: zone.local(2025, 9, 15, 12),
      barometer_abs: 1013.0,
      barometer_rel: 1013.0,
      gust_speed: 1.0,
      humidity: 50,
      light: 0.0,
      rain_day: 0.2,
      rain_rate: 1.2,
      temperature: 15.0,
      uv: 0,
      uvi: 0.0,
      wind_dir: 180,
      wind_speed: 1.0
    )
    WeatherMeasurement.create!(
      reading_date_time: zone.local(2026, 1, 28, 12),
      barometer_abs: 1013.0,
      barometer_rel: 1013.0,
      gust_speed: 1.0,
      humidity: 50,
      light: 0.0,
      rain_day: 4.4,
      rain_rate: 3.6,
      temperature: 8.0,
      uv: 0,
      uvi: 0.0,
      wind_dir: 180,
      wind_speed: 1.0
    )

    old_report = Report.create!(year: 2025, month: 9, total_rain: 0.2, month_mean_pressure: 699.3)
    old_report.entries.create!(
      day: 15,
      mean_temp: 15.0,
      rain: 0.2,
      mean_pressure: 449.6,
      high_pressure: 1010.0,
      low_pressure: 43.0
    )
    old_report.entries.create!(
      day: 15,
      hour: 12,
      mean_temp: 15.0,
      rain: 0.1,
      mean_pressure: 1012.0,
      high_pressure: 1013.0,
      low_pressure: 1011.0
    )

    new_report = Report.create!(year: 2026, month: 1, total_rain: 4.4)
    new_report.entries.create!(
      day: 28,
      mean_temp: 8.0,
      rain: 4.4,
      mean_pressure: 1015.0,
      high_pressure: 1018.0,
      low_pressure: 1012.0
    )

    Record.create!(
      scope: "yearly",
      year: 2025,
      highest_daily_rain: 0.2,
      highest_daily_rain_date: Date.new(2025, 9, 15),
      wettest_month: 9,
      wettest_month_year: 2025,
      wettest_month_total: 0.2,
      lowest_pressure: 0.0
    )

    WeatherData::HistoricalCorrection.call

    assert_in_delta 5.08, WeatherMeasurement.find_by!(reading_date_time: zone.local(2025, 9, 15, 12)).rain_day, 0.001
    assert_in_delta 1.2, WeatherMeasurement.find_by!(reading_date_time: zone.local(2025, 9, 15, 12)).rain_rate, 0.001
    assert_in_delta 4.4, WeatherMeasurement.find_by!(reading_date_time: zone.local(2026, 1, 28, 12)).rain_day, 0.001

    daily = old_report.entries.daily.find_by!(day: 15)
    hourly = old_report.entries.hourly.find_by!(day: 15, hour: 12)
    assert_in_delta 5.08, daily.rain, 0.001
    assert_in_delta 2.54, hourly.rain, 0.001
    assert_nil daily.mean_pressure
    assert_nil daily.low_pressure
    assert_in_delta 5.08, old_report.reload.total_rain, 0.001
    assert_nil old_report.month_mean_pressure

    assert_in_delta 4.4, new_report.entries.daily.find_by!(day: 28).rain, 0.001
    assert_in_delta 4.4, new_report.reload.total_rain, 0.001

    yearly = Record.find_by!(scope: "yearly", year: 2025)
    assert_in_delta 5.08, yearly.highest_daily_rain, 0.001
    assert_in_delta 5.08, yearly.wettest_month_total, 0.001
    assert yearly.lowest_pressure.nil? || yearly.lowest_pressure >= 850
  end
end
