module WeatherData
  class HourlyAggregator
    include WeatherUnitConversions
    include WindVectorAveraging

    EXPECTED_MEASUREMENTS_PER_HOUR = 60

    attr_reader :datetime, :measurements

    def initialize(datetime)
      @datetime = normalize_time(datetime)
      @measurements = fetch_measurements
    end

    def aggregate
      report = find_or_create_report
      entry = create_or_update_entry(report)

      entry
    end

    private

    # TimeWithZone is not a Time, and Time.parse follows the system zone.
    # Report hours are Pacific, matching the daily aggregator.
    def normalize_time(datetime)
      case datetime
      when ActiveSupport::TimeWithZone
        datetime
      when Time, DateTime
        datetime.in_time_zone("America/Los_Angeles")
      else
        Time.zone.parse(datetime.to_s)
      end
    end

    def fetch_measurements
      start_time = @datetime.beginning_of_hour
      end_time = @datetime.end_of_hour

      WeatherMeasurement.where(reading_date_time: start_time..end_time)
                       .order(:reading_date_time)
    end

    def find_or_create_report
      Report.find_or_create_by!(year: @datetime.year, month: @datetime.month)
    end

    def create_or_update_entry(report)
      entry = report.entries.find_or_initialize_by(day: @datetime.day, hour: @datetime.hour)

      if measurements.empty?
        entry.assign_attributes(no_data_attributes)
      else
        entry.assign_attributes(calculate_hourly_stats)
        entry.partial_period = is_partial_hour?
      end

      entry.save!
      entry
    end

    def no_data_attributes
      {
        mean_temp: nil,
        high_temp: nil,
        high_temp_time: nil,
        low_temp: nil,
        low_temp_time: nil,
        heat_degree_days: nil,
        cool_degree_days: nil,
        rain: nil,
        avg_wind_speed: nil,
        high_wind_speed: nil,
        high_wind_time: nil,
        wind_dir: nil,
        wind_dir_compass: nil,
        mean_pressure: nil,
        high_pressure: nil,
        high_pressure_time: nil,
        low_pressure: nil,
        low_pressure_time: nil,
        partial_period: false
      }
    end

    def calculate_hourly_stats
      temps_c = measurements.map(&:temperature)
      mean_temp_c = temps_c.sum / temps_c.size

      high_measurement = measurements.max_by(&:temperature)
      low_measurement = measurements.min_by(&:temperature)
      gust_measurement = measurements.max_by(&:gust_speed)
      pressure_measurements = measurements.select { |m| SeaLevelPressure.plausible?(m.sea_level_pressure_qff) }
      high_pressure_measurement = pressure_measurements.max_by(&:sea_level_pressure_qff)
      low_pressure_measurement = pressure_measurements.min_by(&:sea_level_pressure_qff)

      wind_dir_degrees = self.class.calculate_dominant_wind_direction(measurements)
      wind_dir_compass = degrees_to_compass(wind_dir_degrees)

      wind_speeds_mps = measurements.map(&:wind_speed)
      avg_wind_speed_mps = wind_speeds_mps.sum / wind_speeds_mps.size

      pressures = pressure_measurements.map(&:sea_level_pressure_qff)
      mean_pressure = pressures.any? ? (pressures.sum / pressures.size) : nil

      total_rain_mm = hour_rain_mm

      # Convert mean temp to Fahrenheit for degree day calculations
      mean_temp_f = celsius_to_fahrenheit(mean_temp_c)

      {
        mean_temp: mean_temp_c,
        high_temp: high_measurement.temperature,
        high_temp_time: format_time(high_measurement.reading_date_time),
        low_temp: low_measurement.temperature,
        low_temp_time: format_time(low_measurement.reading_date_time),
        heat_degree_days: calculate_heat_degree_days(mean_temp_f) / 24.0, # Proportional to hour
        cool_degree_days: calculate_cool_degree_days(mean_temp_f) / 24.0, # Proportional to hour
        rain: total_rain_mm,
        avg_wind_speed: avg_wind_speed_mps,
        high_wind_speed: gust_measurement.gust_speed,
        high_wind_time: format_time(gust_measurement.reading_date_time),
        wind_dir: wind_dir_degrees,
        wind_dir_compass: wind_dir_compass,
        mean_pressure: mean_pressure,
        high_pressure: high_pressure_measurement&.sea_level_pressure_qff,
        high_pressure_time: format_time(high_pressure_measurement&.reading_date_time),
        low_pressure: low_pressure_measurement&.sea_level_pressure_qff,
        low_pressure_time: format_time(low_pressure_measurement&.reading_date_time)
      }
    end

    def hour_rain_mm
      result = WeatherData::RainTotal.attribute(measurements.to_a, baseline: rain_baseline)
      result.hourly_mm[@datetime.in_time_zone("America/Los_Angeles").hour] || 0.0
    end

    def rain_baseline
      WeatherMeasurement.where(reading_date_time: ...@datetime.beginning_of_hour)
                       .order(reading_date_time: :desc)
                       .first
    end

    def is_partial_hour?
      measurements.count < (EXPECTED_MEASUREMENTS_PER_HOUR * 0.8)
    end

    def format_time(datetime)
      return nil if datetime.nil?
      datetime.in_time_zone("America/Los_Angeles").strftime("%H:%M")
    end
  end
end
