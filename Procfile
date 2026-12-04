web: bundle exec puma -C config/puma.rb
release: env -u PS_DATABASE_URL DATABASE_URL="${PS_DATABASE_DIRECT_URL:-$DATABASE_URL}" bundle exec rails db:migrate
sidekiq: bundle exec sidekiq