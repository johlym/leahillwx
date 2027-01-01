# frozen_string_literal: true

# Rain from the old listener was stored in inches, while the rest of the app
# treats rain as millimeters. Pressure dropouts were averaged into reports and
# stretched the Trends charts.
class ConvertLegacyInchRainAndInvalidPressure < ActiveRecord::Migration[8.1]
  def up
    safety_assured do
      WeatherData::HistoricalCorrection.call
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
