source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4"

# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"

# Use Tailwind CSS for mobile-first styling [https://github.com/rails/tailwindcss-rails]
gem "tailwindcss-rails"

# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"

# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"

# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"

# Use sqlite3 as the database for Active Record
gem "sqlite3", ">= 2.1"

# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Database-backed cache, job queue, and Action Cable (zero Redis required)
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Password hashing
gem "bcrypt", "~> 3.1.7"

# Payment gateway integrations
gem "mercadopago-sdk", "~> 3.5"
gem "rqrcode", "~> 2.2"

# OSS Observability (structured JSON logs + Prometheus /metrics)
gem "lograge", "~> 0.14"
gem "yabeda-rails", "~> 0.9"
gem "yabeda-prometheus", "~> 0.9"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false
  gem "bundler-audit", require: false
  gem "rubocop-rails-omakase", require: false
end

group :test do
  gem "mocha"
end
