require "test_helper"

class PwaControllerTest < ActionDispatch::IntegrationTest
  test "serves valid PWA manifest" do
    get pwa_manifest_url
    assert_response :success
    manifest = JSON.parse(response.body)
    assert_equal "Fidecard Pagos", manifest["name"]
    assert_equal "standalone", manifest["display"]
    assert_equal "/", manifest["start_url"]
  end

  test "serves PWA service worker" do
    get pwa_service_worker_url
    assert_response :success
    assert_includes response.body, "skipWaiting"
  end

  test "layout uses mobile viewport and excludes legacy jQuery Mobile CDNs" do
    get login_url
    assert_response :success
    assert_select "meta[name='viewport']"
    assert_select "link[rel='manifest']"
    assert_not_includes response.body, "jquery.mobile"
    assert_not_includes response.body, "code.jquery.com"
  end
end
