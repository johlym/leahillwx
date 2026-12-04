# Mark existing migrations as safe
StrongMigrations.start_after = 20260715224630

# Set timeouts for migrations.
# Release runs db:migrate on the direct connection (port 5432), not PgBouncer,
# so these session SET timeouts survive. Do not point that command at the pooler.
StrongMigrations.lock_timeout = 10.seconds
StrongMigrations.statement_timeout = 1.hour

# Analyze tables after indexes are added
# Outdated statistics can sometimes hurt performance
StrongMigrations.auto_analyze = true

# Production is PlanetScale Postgres 18. Development and test checks follow
# this version instead of the local server.
StrongMigrations.target_version = 18

# Add custom checks
# StrongMigrations.add_check do |method, args|
#   if method == :add_index && args[0].to_s == "users"
#     stop! "No more indexes on the users table"
#   end
# end

# Remove invalid indexes when rerunning migrations
# StrongMigrations.remove_invalid_indexes = true

# Make some operations safe by default
# See https://github.com/ankane/strong_migrations#safe-by-default
# StrongMigrations.safe_by_default = true
