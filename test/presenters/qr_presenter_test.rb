require "test_helper"

class QrPresenterTest < ActiveSupport::TestCase
  test "renders viewbox-scaled SVG QR or nil for blank input" do
    assert_nil QrPresenter.svg(nil)
    assert_nil QrPresenter.svg("")

    svg = QrPresenter.svg("https://fidecard.ar/test", module_size: 4)
    assert_includes svg, "<svg"
    assert_includes svg, "viewBox="
  end
end
