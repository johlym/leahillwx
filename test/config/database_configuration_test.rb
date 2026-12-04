require "test_helper"

class DatabaseConfigurationTest < ActiveSupport::TestCase
  POOLER_URL = "postgresql://app:secret@us-east-1.pg.psdb.cloud:6432/postgres?sslmode=verify-full&sslrootcert=system&connect_timeout=10".freeze
  DIRECT_URL = "postgresql://migrator:secret@us-east-1.pg.psdb.cloud:5432/postgres?sslmode=verify-full&sslrootcert=system".freeze
  HEROKU_URL = "postgres://user:secret@ec2-1.compute.amazonaws.com:5432/d123?sslmode=require".freeze

  test "production prefers the pooler url and strips ssl query params" do
    config = production_config(PS_DATABASE_URL: POOLER_URL, DATABASE_URL: HEROKU_URL)

    assert_equal "postgresql://app:secret@us-east-1.pg.psdb.cloud:6432/postgres?connect_timeout=10", config["url"]
    assert_equal false, config["prepared_statements"]
    assert_equal "verify-full", config["sslmode"]
    assert_equal "/etc/ssl/certs/ca-certificates.crt", config["sslrootcert"]
  end

  test "production falls back to heroku and leaves its ssl params alone" do
    config = production_config(DATABASE_URL: HEROKU_URL)

    assert_equal HEROKU_URL, config["url"]
    assert_equal false, config["prepared_statements"]
    assert_nil config["sslmode"]
    assert_nil config["sslrootcert"]
  end

  test "a direct planetscale url also pins the heroku ca bundle" do
    config = production_config(PS_DATABASE_URL: DIRECT_URL)

    assert_equal "postgresql://migrator:secret@us-east-1.pg.psdb.cloud:5432/postgres", config["url"]
    assert_equal "verify-full", config["sslmode"]
    assert_equal "/etc/ssl/certs/ca-certificates.crt", config["sslrootcert"]
  end

  test "rails uses the pooler url even when DATABASE_URL still points at heroku" do
    resolved = nil
    with_env(PS_DATABASE_URL: POOLER_URL, DATABASE_URL: HEROKU_URL) do
      loaded = YAML.safe_load(ERB.new(Rails.root.join("config/database.yml").read).result, aliases: true)
      resolved = ActiveRecord::DatabaseConfigurations.new(loaded).find_db_config("production")
    end

    assert_equal "us-east-1.pg.psdb.cloud", resolved.host
    assert_equal 6432, resolved.configuration_hash[:port]
    assert_equal false, resolved.configuration_hash[:prepared_statements]
    assert_equal "verify-full", resolved.configuration_hash[:sslmode]
    assert_equal "/etc/ssl/certs/ca-certificates.crt", resolved.configuration_hash[:sslrootcert]
    assert_equal "10", resolved.configuration_hash[:connect_timeout]
  end

  private

  def production_config(env)
    with_env(env) do
      rendered = ERB.new(Rails.root.join("config/database.yml").read).result
      YAML.safe_load(rendered, aliases: true).fetch("production")
    end
  end

  def with_env(env)
    keys = %w[PS_DATABASE_URL DATABASE_URL]
    previous = keys.to_h { |key| [ key, ENV[key] ] }
    keys.each { |key| ENV.delete(key) }
    env.each { |key, value| ENV[key.to_s] = value }
    yield
  ensure
    previous.each do |key, value|
      if value.nil?
        ENV.delete(key)
      else
        ENV[key] = value
      end
    end
  end
end
