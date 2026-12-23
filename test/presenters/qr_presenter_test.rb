require "test_helper"

class QrPresenterTest < ActiveSupport::TestCase
  test "renders viewbox-scaled SVG QR or nil for blank input" do
    assert_nil QrPresenter.svg(nil)
    assert_nil QrPresenter.svg("")

    svg = QrPresenter.svg("https://fidecard.ar/test", module_size: 4)
    assert_includes svg, "<svg"
    assert_includes svg, "viewBox="

    # Second call should return the exact cached SVG string without re-rendering
    RQRCode::QRCode.expects(:new).never
    cached_svg = QrPresenter.svg("https://fidecard.ar/test", module_size: 4)
    assert_equal svg, cached_svg
  end
end
