source "https://rubygems.org"

ruby file: ".ruby-version"

gem "barnes", "~> 1.0"
# 1.27.1 is the floor for the bootsnap advisory published after 1.25.0.
gem "bootsnap", "~> 1.27", ">= 1.27.1", require: false
gem "cssbundling-rails", "~> 1.4"
gem "dotenv", "~> 3.2"
gem "ephem", "~> 0.5"
gem "httparty", "~> 0.24.0"
gem "jbuilder", "~> 2.14"
gem "jsbundling-rails", "~> 1.3"
gem "oas_rails", "~> 1.3"
gem "parallel", "~> 1.24"
gem "pg", "~> 1.6"
gem "propshaft", "~> 1.3"
# 8.0.3 fixes the November 2026 Puma connection advisories. 8.0.4 also
# closes fatal TLS read errors (GHSA-4v6q-hvv7-49h9). 8.0.5 fixes
# request-path parsing that can bypass proxy URL rules (GHSA-w67v-xw8r-x55m).
gem "puma", ">= 8.0.5", "< 8.1"
# 8.1.4 accepts redis-rb 6 in the Action Cable adapter. 8.1.3.x raises
# Gem::LoadError (can't activate redis >= 4, < 6) once redis 6 is loaded.
# 8.1.4.1 is the floor for the November 2026 Rails security advisories.
gem "rails", "~> 8.1.4", ">= 8.1.4.1"
gem "redis", ">= 5.4"
# Floors for 2026 advisories so Bundler cannot activate a vulnerable copy.
# crass GHSA-pq4g-8rxf-4g29; erb CVE-2026-41316;
# resolv CVE-2026-80212 and CVE-2026-80213; zlib CVE-2026-27820.
# addressable GHSA-4w5q-wg7v-w6gp and the 2.9.0 template, path, and display_uri advisories.
# addressable 2.10.0 covers CVE-2026-141524 through CVE-2026-141531.
# nokogiri GHSA-4p39-36wj-23h4, GHSA-v995-44v6-5fqm, GHSA-3w22-6jfg-527w.
# rails-html-sanitizer GHSA-cpgf-5mjf-73p7, GHSA-h7wh-q2qr-458c.
# msgpack CVE-2026-126366 (JRuby unpacker, GHSA-73v3-wf97-vpgj).
# rack CVE-2026-142590, CVE-2026-142594, GHSA-58mf-c3jj-277p.
# websocket-driver CVE-2026-140015, GHSA-pf93-24xc-xgxc.
# crass 1.0.10, msgpack 1.8.8, and nokogiri 1.19.8 are the January 2027 floors.
gem "addressable", ">= 2.10.0"
gem "crass", ">= 1.0.10"
gem "erb", ">= 6.0.7"
gem "msgpack", ">= 1.8.8"
gem "nokogiri", ">= 1.19.8"
gem "rack", ">= 3.2.9"
gem "rails-html-sanitizer", ">= 1.7.2"
# action_text-trix 2.1.20 fixes the January 2027 Trix XSS and sanitizer advisories.
gem "action_text-trix", ">= 2.1.20"
# rdoc 8.2.0 fixes the preview-server and ri path advisories.
gem "rdoc", ">= 8.2.0"
gem "resolv", ">= 0.7.2"
gem "websocket-driver", ">= 0.9.1"
gem "zlib", ">= 3.2.3"
gem "rack-attack", "~> 6.7"
gem "sentry-rails"
gem "sentry-ruby"
gem "sentry-sidekiq"
gem "sidekiq", "~> 8.1"
gem "sidekiq-cron", "~> 2.3"
gem "stimulus-rails", "~> 1.3"
gem "turbo-rails", "~> 2.0"
gem "view_component", "~> 4.20"
gem "strong_migrations"

group :development, :test do
  gem "brakeman", require: false
  gem "bundler-audit", require: false
  gem "database_consistency", require: false
  # N+1 detection. PostgreSQL fingerprints work without the optional pg_query extension.
  gem "prosopite", "~> 2.5"
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "annotaterb"
  gem "web-console"
  gem "ruby-lsp-rails", require: false
end

group :test do
  gem "capybara"
  gem "cuprite"
  # 1.3.3 fixes report XSS and resultset path traversal (GHSA-22cm-mw22-5p4v,
  # GHSA-v34c-wjr3-v6v9).
  gem "simplecov", ">= 1.3.3", require: false
end

gem "astronoby", "~> 0.10.0"
