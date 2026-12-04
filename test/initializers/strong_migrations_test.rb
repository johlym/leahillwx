# frozen_string_literal: true

require "test_helper"

class StrongMigrationsTest < ActiveSupport::TestCase
  test "target version matches PlanetScale Postgres 18" do
    assert_equal 18, StrongMigrations.target_version
  end
end
