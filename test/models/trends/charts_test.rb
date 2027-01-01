# frozen_string_literal: true

require "test_helper"

class Trends::ChartsTest < ActiveSupport::TestCase
  test "aqi daily chart keeps a single day visible" do
    zone = ActiveSupport::TimeZone["America/Los_Angeles"]
    Aqi.upsert_reading!(
      observed_at: zone.local(2027, 1, 1, 10).utc,
      pm2_5: 23.5,
      epa_aqi: 76,
      source: "airnow"
    )

    chart = Trends::Charts.new(analyzer: TrendsAnalyzer.new(year: 2027)).aqi_daily_chart

    assert chart
    assert_equal [ "Jan 1" ], chart[:data][:labels]
    assert_equal 3, chart[:data][:datasets][0][:pointRadius]
    assert_equal 3, chart[:data][:datasets][1][:pointRadius]
    assert_in_delta 76.0, chart[:data][:datasets][0][:data].first, 0.01
  end

  test "cumulative rain chart starts at zero" do
    report = Report.create!(year: 2027, month: 1)
    report.entries.create!(day: 1, mean_temp: 4.0, rain: 0.0, mean_pressure: 1012.0)

    chart = Trends::Charts.new(analyzer: TrendsAnalyzer.new(year: 2027)).rain_cumulative_chart

    assert chart
    assert_equal true, chart[:options][:beginAtZero]
  end
end
