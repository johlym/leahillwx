# frozen_string_literal: true

require "test_helper"

class WeatherMeasurements::TotalCountTest < ActiveSupport::TestCase
  test "read initializes from the database when redis key is missing" do
    expected = WeatherMeasurement.count

    assert_equal expected, WeatherMeasurements::TotalCount.read
    assert_equal expected, Sidekiq.redis { |redis|
      Integer(redis.get(WeatherMeasurements::TotalCount.redis_key))
    }
  end

  test "increment updates the cached count without recounting" do
    baseline = WeatherMeasurements::TotalCount.read

    assert_equal 0, count_star_queries {
      assert_equal baseline + 3, WeatherMeasurements::TotalCount.increment!(by: 3)
    }
    assert_equal baseline + 3, WeatherMeasurements::TotalCount.read
  end

  test "create callback increments the cached total count" do
    before = WeatherMeasurement.count

    create_measurement!(reading_date_time: Time.current)
    assert_equal before + 1, WeatherMeasurements::TotalCount.read
    assert_equal WeatherMeasurement.count, WeatherMeasurements::TotalCount.read

    create_measurement!(reading_date_time: 1.minute.from_now)
    assert_equal before + 2, WeatherMeasurements::TotalCount.read
    assert_equal WeatherMeasurement.count, WeatherMeasurements::TotalCount.read
  end

  test "recalculate replaces a stale redis value" do
    expected = WeatherMeasurement.count
    Sidekiq.redis do |redis|
      redis.set(WeatherMeasurements::TotalCount.redis_key, 999)
    end

    assert_equal expected, WeatherMeasurements::TotalCount.recalculate!
    assert_equal expected, WeatherMeasurements::TotalCount.read
  end

  test "increment does not overwrite an existing redis value with a table recount" do
    Sidekiq.redis do |redis|
      redis.set(WeatherMeasurements::TotalCount.redis_key, 50)
    end

    assert_equal 53, WeatherMeasurements::TotalCount.increment!(by: 3)
    assert_equal 53, WeatherMeasurements::TotalCount.read
  end

  test "increment seeds a missing key from the table count without a second incr" do
    WeatherMeasurements::TotalCount.clear!
    expected = WeatherMeasurement.count

    assert_equal 1, count_star_queries {
      assert_equal expected, WeatherMeasurements::TotalCount.increment!(by: 1)
    }
    assert_equal expected, WeatherMeasurements::TotalCount.read
  end

  test "a second create does not recount the table" do
    create_measurement!(reading_date_time: Time.current)

    assert_equal 0, count_star_queries {
      create_measurement!(reading_date_time: 1.minute.from_now)
    }
    assert_equal WeatherMeasurement.count, WeatherMeasurements::TotalCount.read
  end

  private

  def count_star_queries
    queries = []
    callback = lambda { |*, payload| queries << payload[:sql].to_s }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    queries.count { |sql| sql.match?(/SELECT COUNT\(\*\)/i) && sql.include?("weather_measurements") }
  end


  def create_measurement!(**attrs)
    WeatherMeasurement.create!(
      {
        reading_date_time: Time.current,
        barometer_abs: 1013.25,
        barometer_rel: 1013.25,
        gust_speed: 1.0,
        light: 100,
        humidity: 50,
        temperature: 20,
        rain_day: 0,
        rain_rate: 0,
        uv: 0,
        uvi: 0,
        wind_dir: 180,
        wind_speed: 1.0
      }.merge(attrs)
    )
  end
end
