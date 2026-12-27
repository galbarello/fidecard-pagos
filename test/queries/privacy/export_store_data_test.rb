# frozen_string_literal: true

require "test_helper"

module Privacy
  class ExportStoreDataTest < ActiveSupport::TestCase
    test "exports store summary and retained ARCA invoices and logs audit" do
      store = stores(:foo_store)
      data = ExportStoreData.call(store, requested_by: "owner:1")

      assert_equal store.id, data.dig(:store, :id)
      assert_equal store.name, data.dig(:store, :name)
      assert data.key?(:fiscal_invoices_retained_10y)
      assert PrivacyAuditLog.exists?(store: store, subject_type: "Store", subject_id: store.id, action: "access_export")
    end
  end
end
