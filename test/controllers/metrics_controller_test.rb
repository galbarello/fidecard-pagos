# frozen_string_literal: true

require "test_helper"

class MetricsControllerTest < ActionDispatch::IntegrationTest
  test "GET /metrics returns Prometheus text metrics when METRICS_TOKEN is unset" do
    original = ENV["METRICS_TOKEN"]
    ENV["METRICS_TOKEN"] = nil

    get metrics_url
    assert_response :success
    assert_includes response.media_type, "text/plain"
  ensure
    ENV["METRICS_TOKEN"] = original
  end

  test "GET /metrics enforces bearer token when METRICS_TOKEN is set" do
    original = ENV["METRICS_TOKEN"]
    ENV["METRICS_TOKEN"] = "secret-scrape-token"

    get metrics_url
    assert_response :unauthorized

    get metrics_url, headers: { "Authorization" => "Bearer secret-scrape-token" }
    assert_response :success
  ensure
    ENV["METRICS_TOKEN"] = original
  end
end
