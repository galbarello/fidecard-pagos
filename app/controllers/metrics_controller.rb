# frozen_string_literal: true

class MetricsController < ActionController::Base
  before_action :authorize_metrics!

  def show
    status, headers, body = Yabeda::Prometheus::Exporter.rack_app.call(request.env)
    headers.each { |k, v| response.headers[k] = v }
    chunks = []
    body.each { |part| chunks << part } if body.respond_to?(:each)
    body.close if body.respond_to?(:close)
    render plain: chunks.join, status: status
  end

  private

  def authorize_metrics!
    expected = ENV["METRICS_TOKEN"].to_s
    return if expected.empty?

    provided = request.authorization.to_s.delete_prefix("Bearer ").strip
    head :unauthorized unless provided.bytesize == expected.bytesize &&
                              ActiveSupport::SecurityUtils.secure_compare(provided, expected)
  end
end
