# frozen_string_literal: true

# One-time repair for two historical storage bugs:
# - rain from the old listener was inches, while the app treats rain as mm
# - pressure dropouts (0 hPa, a few hundred hPa) were averaged into reports
module WeatherData
  class HistoricalCorrection
    INCH_TO_MM = 25.4
    RAIN_CUTOFF_UTC = Time.utc(2026, 1, 13, 23, 23, 55)
    REPORT_CUTOFF_DATE = Date.new(2026, 1, 14)
    PRESSURE_MIN = SeaLevelPressure::PLAUSIBLE_HPA.begin
    PRESSURE_MAX = SeaLevelPressure::PLAUSIBLE_HPA.end

    def self.call
      new.call
    end

    def call
      Prosopite.pause if defined?(Prosopite)
      convert_measurement_rain
      convert_report_rain
      clear_implausible_pressure
      recompute_monthly_stats
      refresh_records
    ensure
      Prosopite.resume if defined?(Prosopite)
    end

    private

    def connection
      ActiveRecord::Base.connection
    end

    def convert_measurement_rain
      connection.execute <<~SQL.squish
        UPDATE weather_measurements
        SET rain_day = rain_day * #{INCH_TO_MM}
        WHERE reading_date_time < #{connection.quote(RAIN_CUTOFF_UTC)}
          AND rain_day IS NOT NULL
          AND rain_day <> 0
      SQL
    end

    def convert_report_rain
      connection.execute <<~SQL.squish
        UPDATE report_entries
        SET rain = rain * #{INCH_TO_MM}
        FROM reports
        WHERE report_entries.report_id = reports.id
          AND report_entries.rain IS NOT NULL
          AND report_entries.rain <> 0
          AND make_date(reports.year, reports.month, report_entries.day) < #{connection.quote(REPORT_CUTOFF_DATE)}
      SQL
    end

    def clear_implausible_pressure
      connection.execute <<~SQL.squish
        UPDATE report_entries
        SET mean_pressure = NULL,
            high_pressure = NULL,
            high_pressure_time = NULL,
            low_pressure = NULL,
            low_pressure_time = NULL
        WHERE (mean_pressure IS NOT NULL AND mean_pressure NOT BETWEEN #{PRESSURE_MIN} AND #{PRESSURE_MAX})
           OR (high_pressure IS NOT NULL AND high_pressure NOT BETWEEN #{PRESSURE_MIN} AND #{PRESSURE_MAX})
           OR (low_pressure IS NOT NULL AND low_pressure NOT BETWEEN #{PRESSURE_MIN} AND #{PRESSURE_MAX})
      SQL

      Record.find_each do |record|
        updates = {}
        updates[:lowest_pressure] = nil if record.lowest_pressure.present? && !SeaLevelPressure.plausible?(record.lowest_pressure)
        updates[:lowest_pressure_at] = nil if updates.key?(:lowest_pressure)
        updates[:highest_pressure] = nil if record.highest_pressure.present? && !SeaLevelPressure.plausible?(record.highest_pressure)
        updates[:highest_pressure_at] = nil if updates.key?(:highest_pressure)
        record.update_columns(updates) if updates.any?
      end
    end

    def recompute_monthly_stats
      Report.find_each do |report|
        WeatherData::MonthlyStatsCalculator.new(report).calculate
      end
    end

    def refresh_records
      Record.where(scope: "yearly").where.not(year: nil).find_each do |record|
        RecordCalculator.new(scope: "yearly", year: record.year).calculate_and_save!
      end
      RecordCalculator.new(scope: "all_time").calculate_and_save! if Record.exists?(scope: "all_time")
    end
  end
end
