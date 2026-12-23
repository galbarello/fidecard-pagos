# frozen_string_literal: true

module ApplicationHelper
  QR_SVG_TAGS = %w[svg path rect g].freeze
  QR_SVG_ATTRIBUTES = %w[version xmlns width height viewBox shape-rendering d fill style transform].freeze

  def render_qr_svg(svg)
    return if svg.blank?

    sanitize(svg, tags: QR_SVG_TAGS, attributes: QR_SVG_ATTRIBUTES)
  end
end
