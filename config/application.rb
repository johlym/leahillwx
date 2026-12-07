require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
# require "active_job/railtie"
require "active_record/railtie"
# require "active_storage/engine"
require "action_controller/railtie"
# require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Leahillwx
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # Station / site local timezone. Date.current and Time.zone then
    # reflect Pacific calendar days (critical for almanac + sky arc).
    config.time_zone = "America/Los_Angeles"

    # PlanetScale Insights reads SQLCommenter comments. `release` is
    # "Release <HEROKU_RELEASE_VERSION>" from Heroku runtime dyno metadata.
    # A blank version leaves that tag off. Production turns the tags on.
    config.active_record.query_log_tags_format = :sqlcommenter
    config.active_record.query_log_tags += [
      { release: -> { QueryReleaseTag.value } },
      { job: -> { SidekiqQueryTags.job } },
      { queue: -> { SidekiqQueryTags.queue } }
    ]

    config.middleware.use Rack::Attack
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
