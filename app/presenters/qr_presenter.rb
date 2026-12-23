# Shared presenter for rendering crisp, viewBox-scaled SVG QR codes
# across POS payment screens, Digital Loyalty Cards, and ARCA Factura C receipts.
class QrPresenter
  DEFAULT_COLOR = "0f172a".freeze

  def self.svg(content, module_size: 6)
    return nil if content.blank?

    RQRCode::QRCode.new(content).as_svg(
      color: DEFAULT_COLOR,
      shape_rendering: "crispEdges",
      module_size: module_size,
      standalone: true,
      use_path: true,
      viewbox: true
    )
  end
end
