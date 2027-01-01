# frozen_string_literal: true

require "test_helper"

class TrendsAnalyzerTest < ActiveSupport::TestCase
  setup do
    report = Report.create!(year: 2024, month: 1, month_mean_pressure: 1010.0)
    report.entries.create!(day: 1, mean_temp: 10.0, high_temp: 15.0, low_temp: 5.0, mean_pressure: 1012.0, high_pressure: 1014.0, low_pressure: 1010.0)
    report.entries.create!(day: 2, mean_temp: 12.0, high_temp: 16.0, low_temp: 6.0, mean_pressure: 1008.0, high_pressure: 1011.0, low_pressure: 1006.0)
  end

  test "yoy_series includes monthly mean pressure" do
    series = TrendsAnalyzer.new(year: 2024).yoy_series
    dataset = series[:datasets].find { |d| d[:year] == 2024 }

    assert_equal 1010.0, dataset[:pressure_mean][0]
  end

  test "yoy_series drops implausible monthly pressure" do
    Report.find_by!(year: 2024, month: 1).update!(month_mean_pressure: 699.3)

    series = TrendsAnalyzer.new(year: 2024).yoy_series
    dataset = series[:datasets].find { |d| d[:year] == 2024 }

    assert_nil dataset[:pressure_mean][0]
  end

  test "rolling_series includes pressure rolling means" do
    rolling = TrendsAnalyzer.new(year: 2024).rolling_series

    assert_equal 3, rolling[:pressures].length
    assert_includes rolling[:pressures].map { |s| s[:label] }, "30-day mean pressure"
    assert rolling[:pressures].all? { |s| s[:data].any? }
  end

  test "rolling_series ignores dropout pressure that would stretch the chart" do
    report = Report.find_by!(year: 2024, month: 1)
    report.entries.create!(
      day: 3,
      mean_temp: 11.0,
      mean_pressure: 449.6,
      high_pressure: 1010.0,
      low_pressure: 43.0
    )
    report.entries.create!(
      day: 4,
      mean_temp: 11.0,
      mean_pressure: 882.3,
      high_pressure: 1018.3,
      low_pressure: 0.0
    )

    rolling = TrendsAnalyzer.new(year: 2024).rolling_series
    pressures = rolling[:pressures].find { |s| s[:window] == 30 }[:data].compact

    assert pressures.all? { |value| value >= 850 }
    assert_in_delta 1010.0, pressures.last, 2.0
  end

  test "anomalies compare the same calendar span instead of a full month" do
    travel_to Date.new(2027, 1, 1) do
      Report.destroy_all
      seed_anomaly_year(2025, jan1_rain_mm: 2.54, rest_of_january_rain_mm: 50.0, temp_c: 4.0)
      seed_anomaly_year(2026, jan1_rain_mm: 5.08, rest_of_january_rain_mm: 80.0, temp_c: 6.0)
      seed_anomaly_year(2027, jan1_rain_mm: 0.0, rest_of_january_rain_mm: 0.0, temp_c: 5.0)

      cards = TrendsAnalyzer.new(year: 2027).anomalies
      rain = cards.find { |card| card[:title] == "Rainfall" }
      temp = cards.find { |card| card[:title] == "Temperature" }

      assert rain
      # Jan 1 normals are 0.10 in and 0.20 in, not the full January totals.
      assert_match(/normal 0\.15 in/, rain[:secondary])
      assert_match(/focus 0\.0 in/, rain[:secondary])
      assert_equal "drier", rain[:trend_label]

      assert temp
      assert_match(/focus 41\.0°/, temp[:secondary])
      assert_match(/normal 41\.0°/, temp[:secondary])
    end
  end

  private

  def seed_anomaly_year(year, jan1_rain_mm:, rest_of_january_rain_mm:, temp_c:)
    report = Report.create!(
      year: year,
      month: 1,
      month_mean_temp: temp_c,
      total_rain: jan1_rain_mm + rest_of_january_rain_mm,
      avg_wind_speed: 1.0,
      month_mean_pressure: 1015.0
    )
    report.entries.create!(
      day: 1,
      mean_temp: temp_c,
      rain: jan1_rain_mm,
      avg_wind_speed: 1.0,
      mean_pressure: 1015.0,
      high_pressure: 1018.0,
      low_pressure: 1012.0
    )
    return if rest_of_january_rain_mm.zero?

    report.entries.create!(
      day: 15,
      mean_temp: temp_c,
      rain: rest_of_january_rain_mm,
      avg_wind_speed: 1.0,
      mean_pressure: 1015.0,
      high_pressure: 1018.0,
      low_pressure: 1012.0
    )
  end
end
