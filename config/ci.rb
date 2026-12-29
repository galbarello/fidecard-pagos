# Run local CI checks using `bin/ci`.
# Validates Zeitwerk autoloading, Minitest unit/integration tests, and Playwright E2E across
# iPhone (WebKit), Android (Chromium), and Desktop Chrome.

CI.run do
  step "Autoloading: Zeitwerk check", "bin/rails zeitwerk:check"
  step "Style: RuboCop", "bundle exec rubocop"
  step "Security: Gem audit", "bundle exec bundle-audit check"
  step "Security: Brakeman", "bundle exec brakeman --no-pager -q"
  step "Tests: Rails Minitest", "bin/rails test"
  step "Tests: Playwright E2E (iPhone, Android, Desktop)", "bin/e2e"
end
